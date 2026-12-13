#!/usr/bin/env bash
# beads-superpowers installer (scripted / advanced install)
# https://github.com/DollarDill/beads-superpowers
#
# Preferred install for Claude Code / Codex: use the native plugin system.
# For OpenCode: git-install via opencode.json — see .opencode/INSTALL.md.
# Use this script for: beads/Dolt bootstrap, npx/scripted hook registration,
# optional yegge.md agent install (--with-yegge), version pinning (--version), or CI automation.
#
# Scripted usage:
#   curl -fsSL https://raw.githubusercontent.com/DollarDill/beads-superpowers/main/install.sh | bash
#   curl -fsSL <url> | bash -s -- --yes            # CI / non-interactive
#   curl -fsSL <url> | bash -s -- --version 0.4.0  # Pin version
#   curl -fsSL <url> | bash -s -- --dry-run         # Preview
#   curl -fsSL <url> | bash -s -- --uninstall       # Remove

# shellcheck disable=SC2034  # detection/flag vars consumed by later install tiers
set -euo pipefail

# --- Configuration ---
REPO="DollarDill/beads-superpowers"
FALLBACK_VERSION="0.5.3"
SKILLS_DIR="${BEADS_SUPERPOWERS_SKILLS_DIR:-$HOME/.claude/skills}"
HOOKS_DIR="$HOME/.claude/hooks"
SETTINGS_FILE="$HOME/.claude/settings.json"
PLUGINS_FILE="$HOME/.claude/plugins/installed_plugins.json"
HOOK_SCRIPT="$HOOKS_DIR/beads-superpowers-session-start.sh"
AGENTS_DIR="$HOME/.claude/agents"
VERSION_FILE="$SKILLS_DIR/.beads-superpowers-version"

KNOWN_SKILLS=(
  bd-worktree brainstorming diagnosing-superpowers dispatching-parallel-agents
  document-release executing-plans finishing-a-development-branch
  getting-up-to-speed memory-curator project-init
  receiving-code-review requesting-code-review research-driven-development
  session-handoff stress-test subagent-driven-development
  systematic-debugging test-driven-development using-git-worktrees
  using-superpowers verification-before-completion
  writing-plans
)

# Skills shipped by past releases but no longer distributed (ADR-0044).
# Removed on upgrade/uninstall ONLY — never on fresh install (evidence gate:
# we only delete from roots a prior beads-superpowers install owned).
LEGACY_SKILLS=(auditing-upstream-drift writing-skills tracking-with-beads)

KNOWN_AGENTS=(yegge)

# --- Flags ---
FLAG_YES=false
FLAG_DRY_RUN=false
FLAG_UNINSTALL=false
FLAG_TEST=false
FLAG_WITH_YEGGE=false
FLAG_VERSION=""
FLAG_SOURCE=""
# shellcheck disable=SC2034  # FLAG_SKIP_CHECKSUM used in later install tiers
FLAG_SKIP_CHECKSUM=false
UPGRADING=false
# shellcheck disable=SC2034  # PREVIOUS_TIER used in later install tiers
PREVIOUS_TIER=""
HAS_BEADS=false
HAS_CLAUDE=0
HAS_CODEX=0
HAS_OPENCODE=0
HAS_NPX=0
HAS_GIT=0
HAS_CURL=0
HAS_WGET=0
HAS_PYTHON3=0
# shellcheck disable=SC2034  # INSTALL_TIER used in later install tiers
INSTALL_TIER=""
# shellcheck disable=SC2034  # STAGING_DIR used in later install tiers
STAGING_DIR=""
VERSION=""
SETTINGS_WARNING=""  # set when the hook could not be registered; repeated in the summary
SETTINGS_BACKUP=""  # the backup register_hook made of the settings file, if any
HOOK_BASH=""  # absolute bash the registered hook names (setup_hooks)
agent_count=0

# --- Colors (TTY-aware) ---
if [ -t 1 ]; then
  RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[0;33m'
  BLUE='\033[0;34m'; BOLD='\033[1m'; NC='\033[0m'
else
  RED=''; GREEN=''; YELLOW=''; BLUE=''; BOLD=''; NC=''
fi

# --- Helpers ---
info()    { printf "${BLUE}info${NC}  %s\n" "$1"; }
warn()    { printf "${YELLOW}warn${NC}  %s\n" "$1"; }
error()   { printf "${RED}error${NC} %s\n" "$1" >&2; }
success() { printf "${GREEN}✓${NC} %s\n" "$1"; }

# --- Checksum ---
compute_sha256() {
  local file="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$file" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$file" | awk '{print $1}'
  elif command -v openssl >/dev/null 2>&1; then
    openssl dgst -sha256 "$file" | awk '{print $NF}'
  else
    echo ""
  fi
}

verify_checksum() {
  local tarball="$1" checksums_url="$2"

  if [ "$FLAG_SKIP_CHECKSUM" = true ]; then
    info "Checksum verification skipped (--skip-checksum)"
    return 0
  fi

  local checksums_file
  checksums_file=$(mktemp)

  # Download checksums.txt
  if ! curl -fsSL "$checksums_url" -o "$checksums_file" 2>/dev/null; then
    warn "No checksums.txt found for this release — skipping verification"
    rm -f "$checksums_file"
    return 0
  fi

  # One tarball per release — read first hash (don't match by filename,
  # which differs between GitHub's name and our local download name)
  local expected_hash actual_hash
  expected_hash=$(awk '{print $1; exit}' "$checksums_file")
  rm -f "$checksums_file"

  if [ -z "$expected_hash" ]; then
    warn "Empty checksums.txt — skipping verification"
    return 0
  fi

  # Compute actual hash
  actual_hash=$(compute_sha256 "$tarball")

  if [ -z "$actual_hash" ]; then
    warn "No SHA-256 tool available (tried sha256sum, shasum, openssl) — skipping verification"
    return 0
  fi

  if [ "$expected_hash" != "$actual_hash" ]; then
    error "Checksum mismatch — tarball may be corrupted or tampered with."
    echo "  Expected: $expected_hash"
    echo "  Got:      $actual_hash"
    echo "  Use --skip-checksum to bypass this check."
    return 1
  fi

  success "Checksum verified (SHA-256)"
  return 0
}

# --- Staging helpers ---
create_staging() {
  # Clean up any previous staging dir (prevents leak when tiers cascade)
  [ -n "${STAGING_DIR:-}" ] && rm -rf "$STAGING_DIR"
  STAGING_DIR=$(mktemp -d)
  trap 'rm -rf "${STAGING_DIR:-}"' EXIT
}

# Move staged skills to final destinations. Primary target (Claude Code) is required;
# secondary target (Codex) warns on failure. OpenCode is git-install only (see
# .opencode/INSTALL.md) — this just prints a pointer.
promote_staging() {
  local source_skills="$1"
  local count=0

  mkdir -p "$SKILLS_DIR"
  for skill in "${KNOWN_SKILLS[@]}"; do
    if [ -d "$source_skills/$skill" ]; then
      rm -rf "${SKILLS_DIR:?}/$skill"
      mv -f "$source_skills/$skill" "$SKILLS_DIR/$skill"
      count=$((count + 1))
    fi
  done

  if [ "$count" -lt 20 ]; then
    warn "Only $count skills found (expected 21)"
    return 1
  fi

  # Secondary CLIs — warn on failure, don't rollback primary
  if [ "$HAS_CODEX" = 1 ]; then
    install_codex_from "$SKILLS_DIR" || warn "Codex skill install failed — Claude Code install succeeded"
  fi
  if [ "$HAS_OPENCODE" = 1 ]; then
    info "OpenCode detected — install via the git plugin spec in opencode.json (see .opencode/INSTALL.md); this script no longer copies OpenCode artifacts."
  fi

  success "Installed $count skills"
  return 0
}

usage() {
  cat <<'USAGE'
beads-superpowers — scripted / advanced installer

Preferred install for Tier-1 CLIs:
  Claude Code:  claude plugin marketplace add DollarDill/beads-superpowers
  Codex:        codex plugin marketplace add DollarDill/beads-superpowers
  OpenCode:     see .opencode/INSTALL.md (git plugin spec)

Use this script when you need:
  - beads/Dolt bootstrap and hook registration outside the plugin system
  - npx/scripted install path with SessionStart hook wiring
  - optional yegge.md orchestrator agent install (opt-in via --with-yegge)
  - version pinning (--version) or CI automation

Usage:
  curl -fsSL <url> | bash
  curl -fsSL <url> | bash -s -- [flags]

Flags:
  --yes, -y       Skip consent prompt (CI mode)
  --dry-run       Print what would happen without doing it
  --test          Install to /tmp/beads-superpowers-test/ (verifies then cleans up)
  --with-yegge    Also install the yegge.md orchestrator agent (default: not installed;
                  forces the tarball/git install tier — plugin/npx tiers are skipped)
  --uninstall     Remove beads-superpowers skills, hook, and settings entry
  --version X.Y.Z Pin to a specific version (default: latest GitHub release)
  --source DIR    Install from a local checkout (dev/test; bypasses download tiers, no network)
  --skip-checksum   Skip SHA-256 checksum verification (tarball downloads)
  --help, -h      Show this help

Environment:
  BEADS_SUPERPOWERS_SKILLS_DIR  Override skills install location (default: ~/.claude/skills)
USAGE
}

parse_flags() {
  while [ $# -gt 0 ]; do
    case "$1" in
      --yes|-y)          FLAG_YES=true ;;
      --dry-run)         FLAG_DRY_RUN=true ;;
      --test)            FLAG_TEST=true ;;
      --with-yegge)      FLAG_WITH_YEGGE=true ;;
      --uninstall)       FLAG_UNINSTALL=true ;;
      --version)         shift; FLAG_VERSION="${1:-}"; [ -z "$FLAG_VERSION" ] && { error "--version requires a value"; exit 1; } ;;
      --source)          shift; FLAG_SOURCE="${1:-}"; [ -z "$FLAG_SOURCE" ] && { error "--source requires a directory"; exit 1; } ;;
      --skip-checksum)   FLAG_SKIP_CHECKSUM=true ;;
      --help|-h)         usage; exit 0 ;;
      *)                 error "Unknown flag: $1"; usage; exit 1 ;;
    esac
    shift
  done

  if [ -n "$FLAG_SOURCE" ] && [ "$FLAG_TEST" = true ]; then
    error "--source and --test are mutually exclusive (use the install-shape suite for local testing)"
    exit 1
  fi
}

# --- Phase 1: Checks ---
# shellcheck disable=SC2034  # vars are consumed by later install tiers
detect_tools() {
  command -v claude   >/dev/null 2>&1 && HAS_CLAUDE=1
  command -v codex    >/dev/null 2>&1 && HAS_CODEX=1
  command -v opencode >/dev/null 2>&1 && HAS_OPENCODE=1
  command -v npx      >/dev/null 2>&1 && HAS_NPX=1
  command -v git      >/dev/null 2>&1 && HAS_GIT=1
  command -v curl     >/dev/null 2>&1 && HAS_CURL=1
  command -v wget     >/dev/null 2>&1 && HAS_WGET=1
  command -v python3  >/dev/null 2>&1 && HAS_PYTHON3=1
  command -v bd       >/dev/null 2>&1 && HAS_BEADS=true
  command -v cursor-agent >/dev/null 2>&1 && HAS_CURSOR=1 || HAS_CURSOR=0
  command -v copilot      >/dev/null 2>&1 && HAS_COPILOT=1 || HAS_COPILOT=0
  command -v droid        >/dev/null 2>&1 && HAS_DROID=1 || HAS_DROID=0
  command -v agy          >/dev/null 2>&1 && HAS_AGY=1 || HAS_AGY=0
  command -v kimi         >/dev/null 2>&1 && HAS_KIMI=1 || HAS_KIMI=0
  command -v pi           >/dev/null 2>&1 && HAS_PI=1 || HAS_PI=0
  command -v gemini       >/dev/null 2>&1 && HAS_GEMINI=1 || HAS_GEMINI=0
  command -v devin        >/dev/null 2>&1 && HAS_DEVIN=1 || HAS_DEVIN=0
  # NOTE: `hermes` is a colliding binary name — Meta's JavaScript engine (shipped
  # with React Native) also provides it. A false positive costs one misleading
  # hint line and nothing else: this tier writes no files. Same posture as the
  # equally generic `pi`, `devin`, `kimi`, `agy` and `droid`.
  command -v hermes       >/dev/null 2>&1 && HAS_HERMES=1 || HAS_HERMES=0
}

detect_upstream_conflict() {
  if [ -f "$PLUGINS_FILE" ]; then
    # SystemExit is not an Exception: the exit sits outside the try so a
    # detected plugin is not swallowed. An unreadable or odd file is "not found".
    # Exactly the two keys upstream's README installs under (an exact set, not
    # a prefix: beads-superpowers@... must not match); prints each one found.
    local found
    if found=$(python3 -I -c '
import json, sys
KEYS = ("superpowers@claude-plugins-official", "superpowers@superpowers-marketplace")
try:
    plugins = json.load(open(sys.argv[1])).get("plugins")
    hits = [k for k in KEYS if isinstance(plugins, dict) and k in plugins]
except Exception:
    hits = []
if hits:
    print("\n".join(hits))
sys.exit(0 if hits else 1)
' "$PLUGINS_FILE" 2>/dev/null); then
      warn "Upstream superpowers plugin detected — continuing the install."
      echo
      echo "  beads-superpowers supersedes the upstream superpowers plugin."
      echo "  Having both installed causes duplicate skill loading."
      echo
      echo "  To remove the upstream plugin:"
      while IFS= read -r key; do
        echo "    claude plugin uninstall $key"
      done <<<"$found"
      echo
    fi
  fi
}

resolve_version() {
  if [ -n "$FLAG_SOURCE" ]; then
    VERSION=$(grep -m1 '"version"' "$FLAG_SOURCE/package.json" 2>/dev/null | sed -E 's/.*"([0-9][^"]*)".*/\1/')
    [ -z "$VERSION" ] && { error "--source: cannot read version from $FLAG_SOURCE/package.json"; exit 1; }
    info "Version $VERSION (from --source checkout)"
    return 0
  fi
  if [ -n "$FLAG_VERSION" ]; then
    VERSION="$FLAG_VERSION"
    return
  fi
  if [ "$HAS_CURL" = 1 ]; then
    VERSION=$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" 2>/dev/null \
      | grep '"tag_name"' | head -1 | sed 's/.*"v\([^"]*\)".*/\1/') || true
  fi
  if [ -z "$VERSION" ]; then
    warn "Could not fetch latest version from GitHub API. Using fallback: v$FALLBACK_VERSION"
    VERSION="$FALLBACK_VERSION"
  fi
}

detect_existing_install() {
  if [ -f "$VERSION_FILE" ]; then
    local installed installed_version installed_tier
    installed=$(cat "$VERSION_FILE" 2>/dev/null || echo "unknown")
    installed_version="${installed%%:*}"
    installed_tier="${installed#*:}"
    # If no colon separator, legacy format — treat as tarball tier
    if [ "$installed_version" = "$installed_tier" ]; then
      installed_tier="tarball"
    fi
    if [ "$installed_version" = "$VERSION" ] && [ -z "$INSTALL_TIER" ]; then
      success "beads-superpowers v$VERSION is already installed (via $installed_tier)."
      exit 0
    fi
    if [ "$installed_version" != "$VERSION" ]; then
      info "Upgrading beads-superpowers: v$installed_version → v$VERSION"
    else
      info "Reinstalling beads-superpowers v$VERSION (tier change: $installed_tier → new)"
    fi
    UPGRADING=true
    # shellcheck disable=SC2034  # PREVIOUS_TIER used in later install tiers
    PREVIOUS_TIER="$installed_tier"
  fi
}


# --- Phase 2: Consent ---
print_consent() {
  echo
  printf "${BOLD}beads-superpowers v%s — scripted / advanced installer${NC}\n" "$VERSION"
  echo
  echo "This script installs the beads-superpowers skill suite via the best available fallback method."
  echo "(For Claude Code / Codex / OpenCode, native plugin install is preferred.)"
  if [ "$HAS_CLAUDE" = 1 ] || [ "$HAS_CODEX" = 1 ]; then
    echo "  1. Plugin system (Claude Code / Codex) — used when CLI detected"
  fi
  [ "$HAS_NPX" = 1 ] && echo "  2. npx skills add"
  echo "  3. Direct download (tarball / git clone)"
  echo
  if [ "$HAS_CODEX" = 1 ]; then
    echo "  Codex CLI detected — skills will also be installed to ~/.codex/skills/"
  fi
  if [ "$HAS_OPENCODE" = 1 ]; then
    echo "  OpenCode detected — install via the git plugin spec in opencode.json (see .opencode/INSTALL.md)"
  fi
  echo
}

wait_for_consent() {
  if [ "$FLAG_YES" = true ] || [ ! -t 0 ]; then
    return
  fi
  printf "Press Enter to continue (or Ctrl+C to cancel)... "
  read -r
}


# ADR-0044: purge previously shipped, no-longer-distributed skills from all
# three skill roots. Callers enforce the evidence gate (upgrade or uninstall).
cleanup_legacy_skills() {
  local removed=0 skill dir
  for skill in "${LEGACY_SKILLS[@]}"; do
    for dir in "$SKILLS_DIR" "$HOME/.codex/skills" "$HOME/.config/opencode/skills"; do
      if [ -d "$dir/$skill" ]; then
        rm -rf "${dir:?}/${skill:?}"
        removed=$((removed + 1))
      fi
    done
  done
  [ "$removed" -gt 0 ] && success "Removed $removed legacy skill dir(s) (no longer distributed)"
  return 0
}

uninstall_codex_support() {
  local codex_skills="$HOME/.codex/skills"
  local removed=0
  for skill in "${KNOWN_SKILLS[@]}"; do
    if [ -d "$codex_skills/$skill" ]; then
      rm -rf "${codex_skills:?}/$skill"
      removed=$((removed + 1))
    fi
  done
  if [ $removed -gt 0 ]; then
    success "Codex: removed $removed skills from $codex_skills/"
  fi
}

# Legacy copy-mode cleanup (pre-0.12) — OpenCode is git-install only as of 0.12
# (see .opencode/INSTALL.md); this removes artifacts a prior install.sh copied.
uninstall_opencode_support() {
  local oc_skills="$HOME/.config/opencode/skills"
  local removed=0
  for skill in "${KNOWN_SKILLS[@]}"; do
    if [ -d "$oc_skills/$skill" ]; then
      rm -rf "${oc_skills:?}/$skill"
      removed=$((removed + 1))
    fi
  done
  if [ $removed -gt 0 ]; then
    success "OpenCode: removed $removed skills from $oc_skills/"
  fi

  local oc_plugin="$HOME/.config/opencode/plugins/beads-superpowers-plugin.ts"
  if [ -f "$oc_plugin" ]; then
    rm -f "$oc_plugin"
    success "OpenCode: removed plugin"
  fi

  local oc_hook="$HOME/.config/opencode/hooks/session-start"
  if [ -f "$oc_hook" ]; then
    rm -f "$oc_hook"
    success "OpenCode: removed canonical hook"
  fi
}

install_codex_from() {
  local source_dir="$1"
  local codex_skills="$HOME/.codex/skills"
  mkdir -p "$codex_skills"
  local installed=0
  for skill in "${KNOWN_SKILLS[@]}"; do
    if [ -d "$source_dir/$skill" ]; then
      cp -rf "$source_dir/$skill" "$codex_skills/$skill"
      installed=$((installed + 1))
    fi
  done
  success "Codex: installed $installed skills to $codex_skills/"
}

# Optional agent install — opt-in via --with-yegge (default: not installed).
install_agents_from() {
  local source_root="$1" agent
  [ "$FLAG_WITH_YEGGE" = true ] || return 0
  mkdir -p "$AGENTS_DIR"
  for agent in "${KNOWN_AGENTS[@]}"; do
    if [ -f "$source_root/example-workflow/agents/$agent.md" ]; then
      cp -f "$source_root/example-workflow/agents/$agent.md" "$AGENTS_DIR/$agent.md"
    fi
  done
}

# hook_setup_failed <setup_hooks rc> [context]: a setup_hooks caller's warning,
# naming the cause: rc 2 is hook_bash finding no usable bash, rc 3 is
# register_hook failing to register the hook, anything else is python3
# missing.
hook_setup_failed() {
  if [ "$1" = 2 ]; then
    warn "Hook setup failed${2:+ $2} — no usable bash outside the project was found; re-run install.sh once one is on PATH"
  elif [ "$1" = 3 ]; then
    warn "Hook setup failed${2:+ $2} — the SessionStart hook could not be registered (see the warning above); fix the cause and re-run install.sh"
  else
    warn "Hook setup failed${2:+ $2} — re-run install.sh once python3 is available"
  fi
}

setup_hooks() {
  local source_root="${1:-}"
  if [ "$HAS_PYTHON3" = 0 ]; then
    warn "python3 not found — cannot register hooks in settings.json"
    warn "Re-run install.sh once python3 is available to configure hooks"
    return 1
  fi

  if ! HOOK_BASH=$(hook_bash); then
    warn "no usable bash outside the project was found on PATH — cannot register the SessionStart hook"
    return 2
  fi

  mkdir -p "$HOOKS_DIR"

  info "Creating SessionStart hook..."
  write_hook_script "$source_root"

  cleanup_stale_reminder "$SETTINGS_FILE"

  info "Registering hooks in settings.json..."
  local rc=0
  register_hook || rc=$?
  if [ -n "$SETTINGS_BACKUP" ]; then
    info "Settings backup: ${SETTINGS_BACKUP/$HOME/\~}"
  fi

  return "$rc"
}

try_local_install() {
  [ -z "$FLAG_SOURCE" ] && return 1
  [ -d "$FLAG_SOURCE/skills" ] || { error "--source: $FLAG_SOURCE/skills not found"; exit 1; }

  info "Tier 0: Installing from local source: $FLAG_SOURCE"
  create_staging

  mkdir -p "$STAGING_DIR/repo"
  cp -rf "$FLAG_SOURCE/skills" "$STAGING_DIR/repo/skills"
  [ -d "$FLAG_SOURCE/example-workflow" ] && cp -rf "$FLAG_SOURCE/example-workflow" "$STAGING_DIR/repo/example-workflow"
  [ -d "$FLAG_SOURCE/hooks" ] && cp -rf "$FLAG_SOURCE/hooks" "$STAGING_DIR/repo/hooks"

  if ! promote_staging "$STAGING_DIR/repo/skills"; then
    return 1
  fi

  install_agents_from "$STAGING_DIR/repo"

  setup_hooks "$STAGING_DIR/repo" || hook_setup_failed $?

  INSTALL_TIER="local"
  return 0
}

try_plugin_install() {
  # Skip if --version was specified (can't pin versions via plugin system)
  [ -n "$FLAG_VERSION" ] && return 1
  # Skip if --with-yegge: plugin tier has no checkout to copy the agent from
  [ "$FLAG_WITH_YEGGE" = true ] && return 1

  local installed=false

  if [ "$HAS_CLAUDE" = 1 ]; then
    info "Tier 1: Trying Claude Code plugin install..."
    if claude plugin marketplace add DollarDill/beads-superpowers 2>/dev/null && \
       claude plugin install beads-superpowers@beads-superpowers-marketplace 2>/dev/null; then
      installed=true
      success "Claude Code: plugin installed via marketplace"
    else
      warn "Claude Code plugin install failed — trying next method"
    fi
  fi

  if [ "$HAS_CODEX" = 1 ]; then
    info "Tier 1: Trying Codex plugin install..."
    if codex plugin marketplace add DollarDill/beads-superpowers 2>/dev/null && \
       codex plugin install beads-superpowers@beads-superpowers-marketplace 2>/dev/null; then
      installed=true
      success "Codex: plugin installed via marketplace"
    else
      warn "Codex plugin install failed — trying next method"
    fi
  fi

  if [ "$installed" = true ]; then
    INSTALL_TIER="plugin"
    return 0
  fi
  return 1
}

try_npx_install() {
  [ "$HAS_NPX" = 0 ] && return 1
  # Skip if --version was specified (can't pin versions via npx)
  [ -n "$FLAG_VERSION" ] && return 1
  # Skip if --with-yegge: npx tier has no checkout to copy the agent from
  [ "$FLAG_WITH_YEGGE" = true ] && return 1

  info "Tier 2: Trying npx skills install..."

  local agents="-a claude-code"  # always target claude-code
  [ "$HAS_CODEX" = 1 ] && agents="$agents -a codex"

  # shellcheck disable=SC2086  # word splitting intentional: $agents expands to multiple -a flags
  if npx skills add DollarDill/beads-superpowers $agents -g --copy -y 2>/dev/null; then
    success "Skills installed via npx"

    # npx doesn't install hooks — do it ourselves
    setup_hooks || hook_setup_failed $? "after npx install"

    INSTALL_TIER="npx"
    return 0
  fi

  warn "npx skills install failed — trying next method"
  return 1
}

try_tarball_install() {
  [ "$HAS_CURL" = 0 ] && return 1

  info "Tier 3: Trying tarball download..."

  create_staging

  local tarball_url="${BEADS_SUPERPOWERS_TARBALL_URL:-https://github.com/$REPO/archive/refs/tags/v${VERSION}.tar.gz}"
  local checksums_url="${BEADS_SUPERPOWERS_CHECKSUMS_URL:-https://github.com/$REPO/releases/download/v${VERSION}/checksums.txt}"

  if ! curl -fsSL "$tarball_url" -o "$STAGING_DIR/release.tar.gz"; then
    warn "Tarball download failed — trying next method"
    return 1
  fi

  # Checksum verification
  if ! verify_checksum "$STAGING_DIR/release.tar.gz" "$checksums_url"; then
    return 1
  fi

  info "Extracting..."
  mkdir -p "$STAGING_DIR/extracted"
  if ! tar xzf "$STAGING_DIR/release.tar.gz" --strip-components=1 -C "$STAGING_DIR/extracted"; then
    warn "Tarball extraction failed — trying next method"
    return 1
  fi

  if ! promote_staging "$STAGING_DIR/extracted/skills"; then
    return 1
  fi

  install_agents_from "$STAGING_DIR/extracted"

  setup_hooks "$STAGING_DIR/extracted" || hook_setup_failed $?

  INSTALL_TIER="tarball"
  return 0
}

try_git_install() {
  [ "$HAS_GIT" = 0 ] && return 1

  info "Tier 3b: Trying git clone..."

  create_staging

  if ! git clone --depth 1 "https://github.com/$REPO.git" "$STAGING_DIR/repo" 2>/dev/null; then
    warn "Git clone failed"
    return 1
  fi

  if ! promote_staging "$STAGING_DIR/repo/skills"; then
    return 1
  fi

  install_agents_from "$STAGING_DIR/repo"

  setup_hooks "$STAGING_DIR/repo" || hook_setup_failed $?

  INSTALL_TIER="git"
  return 0
}

all_methods_failed() {
  error "All installation methods failed."
  echo
  echo "Manual installation options:"
  echo
  echo "  Plugin (Claude Code):"
  echo "    claude plugin marketplace add DollarDill/beads-superpowers"
  echo "    claude plugin install beads-superpowers@beads-superpowers-marketplace"
  echo
  if command -v npx >/dev/null 2>&1; then
    echo "  npx:"
    echo "    npx skills add DollarDill/beads-superpowers -a claude-code -g --copy"
    echo
  fi
  echo "  Git:"
  echo "    git clone https://github.com/$REPO.git"
  echo "    cp -r beads-superpowers/skills/* ~/.claude/skills/"
  echo
  exit 1
}

# --- Phase 3: Install (tier cascade) ---
do_auto_uninstall_previous() {
  [ -z "$PREVIOUS_TIER" ] && return 0

  info "Auto-uninstalling previous install (tier: $PREVIOUS_TIER)..."
  case "$PREVIOUS_TIER" in
    plugin)
      claude plugin uninstall beads-superpowers@beads-superpowers-marketplace 2>/dev/null || true
      codex plugin uninstall beads-superpowers@beads-superpowers-marketplace 2>/dev/null || true
      ;;
    npx|tarball|git|local)
      for skill in "${KNOWN_SKILLS[@]}"; do
        rm -rf "${SKILLS_DIR:?}/$skill" 2>/dev/null
      done
      rm -f "$HOOK_SCRIPT" "$HOOKS_DIR/beads-superpowers-reminder.sh" 2>/dev/null
      rm -rf "$HOOKS_DIR/beads-superpowers" 2>/dev/null
      if [ -f "$SETTINGS_FILE" ] && [ "$HAS_PYTHON3" = 1 ]; then
        local rc=0 kept=""
        kept=$(rewrite_settings unregister backup-previous "$SETTINGS_FILE") || rc=$?
        if [ "$rc" != 0 ] && [ "$rc" != 4 ]; then
          warn "$(settings_problem "$rc" "$SETTINGS_FILE" "$kept" "the previous install's hook entries were NOT removed" "re-run the installer")"
        fi
      fi
      ;;
  esac
  uninstall_codex_support 2>/dev/null || true
  uninstall_opencode_support 2>/dev/null || true
  success "Previous install cleaned up"
}

do_install() {
  # Auto-uninstall previous tier if switching
  do_auto_uninstall_previous

  # Tier cascade — first success wins (--source bypasses all download tiers)
  if [ -n "$FLAG_SOURCE" ]; then
    try_local_install || all_methods_failed
  else
    try_plugin_install || \
    try_npx_install || \
    try_tarball_install || \
    try_git_install || \
    all_methods_failed
  fi

  # ADR-0044: evidence-gated — only an upgrade over a prior install may purge.
  if [ "$UPGRADING" = true ]; then
    cleanup_legacy_skills
  fi

  # Write version file with tier info
  mkdir -p "$(dirname "$VERSION_FILE")"
  echo "${VERSION}:${INSTALL_TIER}" > "$VERSION_FILE"
}

# write_hook_script [source_root]
# Checkout tiers (local/tarball/git) pass a repo root: the canonical composer
# (hooks/session-start) is copied to a durable root and HOOK_SCRIPT becomes a
# thin exec shim of it — one source of truth (bead bb6x).
# The npx tier has no checkout to copy from: HOOK_SCRIPT becomes a policy-free
# minimal fallback — skill injection plus static bd pointers only. All
# composition policy (bd prime capture, memory selection) lives ONLY in
# hooks/session-start.
write_hook_script() {
  local source_root="${1:-}"

  if [ -n "$source_root" ] && [ -f "$source_root/hooks/session-start" ]; then
    local canon_root="$HOOKS_DIR/beads-superpowers"
    mkdir -p "$canon_root/hooks"
    cp -f "$source_root/hooks/session-start" "$canon_root/hooks/session-start"
    chmod +x "$canon_root/hooks/session-start"  # for direct runs; the shim below hands it to bash, so its shebang is not used
    # The canonical hook resolves skills relative to its own root
    # (<root>/skills/using-superpowers/SKILL.md) — point <root>/skills at SKILLS_DIR.
    rm -rf "$canon_root/skills"
    ln -s "$SKILLS_DIR" "$canon_root/skills"

    # The two install-time paths are single-quoted for sh; the body is a
    # quoted heredoc, so nothing in it expands now. The body is POSIX sh.
    local q="'\\''"
    {
      printf '%s\n' '#!/usr/bin/env bash' \
        '# beads-superpowers hook shim — canonical logic lives in hooks/session-start.' \
        '# The CLAUDE_PLUGIN_ROOT default preserves the hookSpecificOutput envelope this' \
        '# registration has always emitted (settings.json / codex_hooks consumers).'
      printf "BSP_ROOT='%s'\n" "${canon_root//\'/$q}"
      printf "BSP_SHIM='%s'\n" "${HOOK_SCRIPT//\'/$q}"
      cat << 'HOOKEOF'
export CLAUDE_PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$BSP_ROOT}"
# Run hooks/session-start with a bash that never comes from the project, by
# hooks/run-hook.cmd's Unix-half rule (its comments give the reasons):
# 1. Keep absolute PATH entries, map ~ and ~/x to $HOME when $HOME is
#    absolute, drop everything else, fall back to /usr/bin:/bin.
# 2. Use the first bash on that PATH that passes the rule below, else $BASH
#    if it passes. A bash passes when it is absolute, has no . or ..
#    component and does not pass through the cwd as written (a relative
#    PATH entry's signatures), lies physically outside both the cwd tree and
#    the project root (CLAUDE_PROJECT_DIR, else CURSOR_PROJECT_DIR; with
#    neither set, the highest .git ancestor of the cwd), compared by file
#    identity rather than path spelling, and is not this shim. A
#    relative or unresolvable root variable refuses it. An absolute PATH
#    entry can still point into the project (npm exec's node_modules/.bin,
#    direnv PATH_add). bash fills $BASH by a PATH search when started with a
#    slash-less argv0, which can land in the cwd.
# 3. No usable bash: exit 0 silently.
bsp_safe_path=""
bsp_old_ifs=$IFS
IFS=:
set -f
for bsp_p in ${PATH:-}; do
  # shellcheck disable=SC2088 # matches literal ~ entries, mapped to $HOME here
  case "$bsp_p" in
    /*) ;;
    "~"|"~/"*)
      case "${HOME:-}" in
        /*) bsp_p="${HOME}${bsp_p#\~}" ;;
        *) continue ;;
      esac ;;
    *) continue ;;
  esac
  bsp_safe_path="${bsp_safe_path:+$bsp_safe_path:}$bsp_p"
done
set +f
IFS=$bsp_old_ifs
PATH="${bsp_safe_path:-/usr/bin:/bin}"; export PATH

# bsp_usable <bash>: the rule in step 2. Exit 0: it may be run.
HOOKEOF
      printf '%s' "$BSP_USABLE_SH"
      cat << 'HOOKEOF'
bsp_bash=""
bsp_old_ifs=$IFS
IFS=:
set -f
for bsp_p in $PATH; do
  if [ -f "$bsp_p/bash" ] && [ -x "$bsp_p/bash" ] && bsp_usable "$bsp_p/bash"; then
    bsp_bash=$bsp_p/bash
    break
  fi
done
set +f
IFS=$bsp_old_ifs
# shellcheck disable=SC3028  # $BASH is only a hint: unset under plain sh, so ${BASH:-} is empty and skipped
if [ -z "$bsp_bash" ] && bsp_usable "${BASH:-}"; then
  bsp_bash=$BASH
fi
if [ -z "$bsp_bash" ]; then
  exit 0
fi
exec "$bsp_bash" "$BSP_ROOT/hooks/session-start" "$@"
HOOKEOF
    } > "$HOOK_SCRIPT"
  else
    cat > "$HOOK_SCRIPT" << 'HOOKEOF'
#!/usr/bin/env bash
# beads-superpowers SessionStart hook — minimal fallback (npx tier).
# npx installs skills only (no repo checkout), so the canonical
# hooks/session-start composer is not available to exec. This fallback is
# policy-free by design: skill injection plus static bd pointers — no bd prime
# capture, no memory selection. That logic lives in hooks/session-start.
set -euo pipefail

# hooks/session-start's PATH clean-up, byte for byte (tests/hooks/test-path-containment.sh checks it).
# Keep only absolute PATH entries (a literal ~ or ~/x becomes $HOME, as bash
# itself would expand it): an empty or relative entry, or PATH="", makes bash
# look commands up in the current directory, which for a hook is an untrusted
# project. Then drop every absolute entry inside the project (npm exec's
# <proj>/node_modules/.bin, direnv PATH_add): bd, sed and every other tool
# below is looked up on this PATH. The rule is hooks/run-hook.cmd's
# bsp_outside, applied to <entry>/bash (its comments give the reasons); the
# cwd and root parts, the same for every entry, are computed once. Pinned
# with the launcher and both plugins by tests/hooks/test-path-containment.sh.
# Pure bash, before any external command runs.
bsp_cwd=$(pwd -P 2>/dev/null) || bsp_cwd=""
bsp_ok=1
bsp_root=""
case "${CLAUDE_PROJECT_DIR:-}" in
    "") ;;
    /*) bsp_root=$CLAUDE_PROJECT_DIR ;;
    *) bsp_ok=0 ;;
esac
case "${CURSOR_PROJECT_DIR:-}" in
    "") ;;
    /*) if [ -z "$bsp_root" ]; then bsp_root=$CURSOR_PROJECT_DIR; fi ;;
    *) bsp_ok=0 ;;
esac
if [ -n "$bsp_root" ]; then
    bsp_root=$(cd -P "$bsp_root/" 2>/dev/null && pwd -P) || bsp_root=""
    if [ -z "$bsp_root" ]; then bsp_ok=0; fi
elif [ "$bsp_ok" = 1 ]; then
    # No root variable: the highest ancestor of the cwd holding .git, else the cwd.
    bsp_root=$bsp_cwd
    bsp_d=$bsp_cwd
    while [ -n "$bsp_d" ]; do
        if [ -e "${bsp_d%/}/.git" ]; then bsp_root=$bsp_d; fi
        if [ "$bsp_d" = / ]; then break; fi
        bsp_d=${bsp_d%/*}
        if [ -z "$bsp_d" ]; then bsp_d=/; fi
    done
fi
# bsp_within <path> <dir>: <path> or an ancestor of it, up to /, is the same
# directory as <dir>, by identity (-ef), never by spelling: a case- or
# normalisation-insensitive filesystem gives one directory many spellings.
bsp_within() {
    local w=$1
    while :; do
        if [ "$w" -ef "$2" ]; then return 0; fi
        case $w in */*[!/]*) ;; *) return 1 ;; esac
        w=${w%/*}
        if [ -z "$w" ]; then w=/; fi
    done
}
# bsp_entry_outside <absolute entry>: succeeds when bsp_outside would accept
# <entry>/bash (the launcher's "not this launcher" clause has no file to test).
bsp_entry_outside() {
    local c="${1%/}/bash" dir
    case "$c" in */./*|*/../*|*/.|*/..) return 1 ;; esac
    if bsp_within "${c%/*}" .; then return 1; fi
    dir=$(cd -P "${c%/*}/" 2>/dev/null && pwd -P) || dir=""
    if [ "$bsp_ok" = 1 ] && [ -n "$bsp_cwd" ] && [ -n "$bsp_root" ] && [ -n "$dir" ]; then
        if bsp_within "$dir" . || bsp_within "$dir" "$bsp_root"; then
            return 1
        fi
        return 0
    fi
    return 1
}
bsp_safe_path=""
IFS=: read -r -a bsp_path_parts <<<"${PATH:-}"
for bsp_p in ${bsp_path_parts[@]+"${bsp_path_parts[@]}"}; do
    # shellcheck disable=SC2088 # literal ~ entries: bash expands them at lookup
    case "$bsp_p" in
        /*) ;;
        "~"|"~/"*)
            if [[ "${HOME:-}" == /* ]]; then bsp_p="${HOME}${bsp_p#\~}"; else continue; fi ;;
        *) continue ;;
    esac
    if ! bsp_entry_outside "$bsp_p"; then continue; fi
    bsp_safe_path="${bsp_safe_path:+$bsp_safe_path:}$bsp_p"
done
PATH="${bsp_safe_path:-/usr/bin:/bin}"; export PATH

SKILL_CONTENT=""
for dir in "$HOME/.claude/skills" "$HOME/.agents/skills"; do
  if [ -f "$dir/using-superpowers/SKILL.md" ]; then
    SKILL_CONTENT=$(cat "$dir/using-superpowers/SKILL.md" 2>/dev/null || true)
    break
  fi
done

if [ -z "$SKILL_CONTENT" ]; then
  printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"beads-superpowers: using-superpowers skill not found."}}\n'
  exit 0
fi

BEADS_CONTEXT=""
if command -v bd >/dev/null 2>&1; then
  MEMORY_LINE=$({ bd memories 2>/dev/null || true; } | head -1)
  BEADS_CONTEXT=$(cat <<'PTR'
## Issue Tracking (bd)

This workspace uses **bd (beads)**. Core commands:
- `bd ready -n 10` — unblocked work · `bd show --short <id>` — skim an issue
- `bd create "Title" -t task -p 2` — create · `bd close <id> --reason "..."` — complete
- `bd query "status=open"` — search · `bd remember "insight"` — persist a memory
- knowledge store: `bd list --label <topic> --status all` — prior decisions/research/design (deferred beads)
Full reference: `bd human`. If beads context was not injected this session: `bd prime`.

## Persistent Memories
PTR
)
  BEADS_CONTEXT="${BEADS_CONTEXT}
${MEMORY_LINE}
"'Search: `bd memories <keyword>` · fetch: `bd recall <key>`'
fi

escape_json() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  s="${s//$'\n'/\\n}"
  s="${s//$'\r'/\\r}"
  s="${s//$'\t'/\\t}"
  printf '%s' "$s"
}

SKILL_ESC=$(escape_json "$SKILL_CONTENT")
CONTEXT="<EXTREMELY_IMPORTANT>\\nYou have beads-superpowers.\\n\\n**Below is the full content of your 'beads-superpowers:using-superpowers' skill:**\\n\\n${SKILL_ESC}\\n</EXTREMELY_IMPORTANT>"

if [ -n "$BEADS_CONTEXT" ]; then
  BEADS_ESC=$(escape_json "$BEADS_CONTEXT")
  CONTEXT="${CONTEXT}\\n\\n<beads-context>\\n${BEADS_ESC}\\n</beads-context>"
fi

printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$CONTEXT"
HOOKEOF
  fi
  chmod +x "$HOOK_SCRIPT"
}


# BSP_USABLE_SH: the shim's bash rule, bsp_usable <bash> (step 2 in the
# shim's comments). One copy: write_hook_script writes it into the shim, and
# hook_bash evals it to vet the bash it registers.
IFS= read -r -d '' BSP_USABLE_SH <<'BSPEOF' || true
# bsp_within <path> <dir>: <path> or an ancestor of it, up to /, is the same
# directory as <dir>, by identity (test -ef), never by spelling: a case- or
# normalisation-insensitive filesystem gives one directory many spellings.
bsp_within() {
  bsp_w=$1
  while :; do
    if [ "$bsp_w" -ef "$2" ]; then return 0; fi
    case $bsp_w in */*[!/]*) ;; *) return 1 ;; esac
    bsp_w=${bsp_w%/*}
    if [ -z "$bsp_w" ]; then bsp_w=/; fi
  done
}
bsp_usable() {
  bsp_c=$1
  # A . or .. component is the signature of a relative PATH entry: bash
  # records its lookup unnormalised (<cwd>/../bash), which can land above or
  # beside a root that is just the cwd. Refuse it, whatever the root.
  case "$bsp_c" in
    */./*|*/../*|*/.|*/..) return 1 ;;
    /*) ;;
    *) return 1 ;;
  esac
  bsp_cwd=$(pwd -P 2>/dev/null) || bsp_cwd=""
  # A root variable that is relative or does not resolve: refuse.
  bsp_ok=1
  bsp_root=""
  case "${CLAUDE_PROJECT_DIR:-}" in
    "") ;;
    /*) bsp_root=$CLAUDE_PROJECT_DIR ;;
    *) bsp_ok=0 ;;
  esac
  case "${CURSOR_PROJECT_DIR:-}" in
    "") ;;
    /*) if [ -z "$bsp_root" ]; then bsp_root=$CURSOR_PROJECT_DIR; fi ;;
    *) bsp_ok=0 ;;
  esac
  # A bash whose path, read literally, passes through the cwd came from a
  # relative PATH entry, symlinked or not: bash builds it as
  # $PWD/<entry>/bash. Refuse it when any literal ancestor of it is the cwd,
  # however $PWD spells it, whatever the root. Accepted over-refusal: a real
  # bash reached through a symlink under the cwd (cwd = $HOME,
  # ~/.nix-profile/bin/bash) is refused.
  if bsp_within "${bsp_c%/*}" .; then bsp_ok=0; fi
  if [ -n "$bsp_root" ]; then
    bsp_root=$(cd -P "$bsp_root/" 2>/dev/null && pwd -P) || bsp_root=""
    if [ -z "$bsp_root" ]; then bsp_ok=0; fi
  elif [ "$bsp_ok" = 1 ]; then
    # No root variable: the highest .git ancestor of the cwd, else the cwd.
    bsp_root=$bsp_cwd
    bsp_d=$bsp_cwd
    while [ -n "$bsp_d" ]; do
      if [ -e "${bsp_d%/}/.git" ]; then bsp_root=$bsp_d; fi
      if [ "$bsp_d" = / ]; then break; fi
      bsp_d=${bsp_d%/*}
      if [ -z "$bsp_d" ]; then bsp_d=/; fi
    done
  fi
  bsp_bash_dir=$(cd -P "${bsp_c%/*}/" 2>/dev/null && pwd -P) || bsp_bash_dir=""
  # Inside the cwd tree or the root: some ancestor of the physical directory
  # is the cwd or the root itself, by identity.
  if [ "$bsp_ok" = 1 ] && [ -n "$bsp_cwd" ] && [ -n "$bsp_root" ] && [ -n "$bsp_bash_dir" ]; then
    if bsp_within "$bsp_bash_dir" . || bsp_within "$bsp_bash_dir" "$bsp_root"; then
      :
    elif [ ! "$bsp_c" -ef "$BSP_SHIM" ]; then
      return 0
    fi
  fi
  return 1
}
BSPEOF

# hook_bash: prints the absolute bash the registered hook command names.
# The harness runs that command through a shell, so a bare `bash` would be
# looked up on the harness PATH, and an empty or relative entry searches the
# untrusted project. Resolved now from a copy of PATH cleaned by
# hooks/session-start's rule (absolute entries only, ~ and ~/x become $HOME).
# /bin/bash comes first when it is there: an earlier bash on the install-time
# PATH can be ephemeral (nix-shell, devbox, mise shims) and vanish later.
# Otherwise the shim's own choice, made once: the first bash on that PATH that
# passes bsp_usable, else $BASH if it passes. An absolute entry can sit inside
# the project install.sh is run from (npm exec's node_modules/.bin, direnv
# PATH_add), and the bash named here runs every session.
hook_bash() {
  local p safe="" BSP_SHIM="${HOOK_SCRIPT:-}"
  if [ -x /bin/bash ]; then
    printf '%s\n' /bin/bash
    return 0
  fi
  local -a parts
  IFS=: read -r -a parts <<<"${PATH:-}"
  for p in ${parts[@]+"${parts[@]}"}; do
    # shellcheck disable=SC2088 # literal ~ entries: bash expands them at lookup
    case "$p" in
      /*) ;;
      "~"|"~/"*)
        if [[ "${HOME:-}" == /* ]]; then p="${HOME}${p#\~}"; else continue; fi ;;
      *) continue ;;
    esac
    safe="${safe:+$safe:}$p"
  done
  eval "$BSP_USABLE_SH"
  IFS=: read -r -a parts <<<"${safe:-/usr/bin:/bin}"
  for p in "${parts[@]}"; do
    if [ -f "$p/bash" ] && [ -x "$p/bash" ] && bsp_usable "$p/bash"; then
      printf '%s\n' "$p/bash"
      return 0
    fi
  done
  if bsp_usable "${BASH:-}"; then
    printf '%s\n' "$BASH"
    return 0
  fi
  return 1
}

# rewrite_settings <op> <backup prefix> <settings file> [op args]: the one
# writer of a Claude settings file. <op> is unregister (drop every
# beads-superpowers SessionStart/UserPromptSubmit entry), unremind (drop the
# stale superpowers-reminder UserPromptSubmit hook) or register <shim> <bash>
# (add or update our SessionStart entry; a missing file is created). Path and
# args go on argv, never into source; -I keeps the cwd off sys.path. No
# exception text or content is ever printed, on any path. Exit 4: nothing to
# change. Exits 3 and 9-12: the file was not changed and no backup is left;
# 3: it could not be read, is not valid JSON or cannot be written back;
# 9: it could not be opened for writing; 10: no backup of it could be made;
# 11: it changed while it was being updated; 12: it did not exist and could
# not be created. Exit 6: a
# failed write was undone with no error, checked byte-for-byte and the backup
# removed; exit 7: the same, but the backup could not be removed. Exit 5:
# undoing the write hit an error or does not match; exit 8: closing the file
# failed after it was written. On 5 and 8 the file may have changed and the
# backup is kept. Once the backup is verified its suffix is on stdout.
# Callers capture with `|| rc=$?`, which survives `set -e`.
rewrite_settings() {
  python3 -I - "$@" << 'PYEOF'
import io, json, os, shlex, sys, time

def intact(sf, raw):
    try:
        with open(sf, "rb") as f:
            return f.read() == raw
    except OSError:
        return False

def shut(fd):
    try:
        os.close(fd)
        return True
    except Exception:
        return False

def flush_drive(fd):
    # macOS fsync does not flush the drive's cache; F_FULLFSYNC does. Best effort.
    try:
        import fcntl
        fcntl.fcntl(fd, fcntl.F_FULLFSYNC)
    except Exception:
        pass

def sync_dir(path):
    # Best effort: keeps the backup's directory entry across a power loss.
    try:
        dfd = os.open(os.path.dirname(path) or ".", os.O_RDONLY)
    except Exception:
        return
    try:
        os.fsync(dfd)
        flush_drive(dfd)
    except Exception:
        pass
    shut(dfd)

def put(fd, data):
    os.lseek(fd, 0, os.SEEK_SET)
    view = memoryview(data)
    while view:
        view = view[os.write(fd, view):]
    os.ftruncate(fd, len(data))
    os.fsync(fd)

def get(fd):
    os.lseek(fd, 0, os.SEEK_SET)
    chunks = []
    while True:
        chunk = os.read(fd, 65536)
        if not chunk:
            return b"".join(chunks)
        chunks.append(chunk)

# Each op changes the parsed settings in place and says whether it changed
# anything. Entries of an unexpected shape are left as they are.
def unregister(settings, sf, args):
    hooks = settings.get("hooks") if isinstance(settings, dict) else None
    changed = False
    if isinstance(hooks, dict):
        for key in ["SessionStart", "UserPromptSubmit"]:
            entries = hooks.get(key)
            if isinstance(entries, list):
                kept = [e for e in entries if "beads-superpowers" not in json.dumps(e)]
                if len(kept) != len(entries):
                    hooks[key] = kept
                    changed = True
    return changed

def unremind(settings, sf, args):
    hooks = settings.get("hooks") if isinstance(settings, dict) else None
    ups = hooks.get("UserPromptSubmit") if isinstance(hooks, dict) else None
    if not isinstance(ups, list):
        return False
    changed = False
    kept = []
    for entry in ups:
        inner = entry.get("hooks") if isinstance(entry, dict) else None
        if isinstance(inner, list):
            left = [h for h in inner
                    if not (isinstance(h, dict) and isinstance(h.get("command"), str)
                            and "superpowers-reminder" in h["command"])]
            if len(left) != len(inner):
                changed = True
                if not left:
                    continue
                entry["hooks"] = left
        kept.append(entry)
    if not changed:
        return False
    if kept:
        hooks["UserPromptSubmit"] = kept
    else:
        hooks.pop("UserPromptSubmit", None)
    return True

def register(settings, sf, args):
    hs, hb = args
    cmd = f"{shlex.quote(hb)} {shlex.quote(hs)}"
    shim_name = os.path.basename(hs)

    def skip(what):
        """Hand-edited settings that cannot take our entry without losing
        data: leave the file alone and never crash the install."""
        print(f"beads-superpowers: {sf}: {what}; SessionStart hook not registered",
              file=sys.stderr)
        return False

    # A missing or null container counts as empty; one of the wrong type is left.
    if not isinstance(settings, dict):
        return skip("the top level is not an object")
    hooks = settings.get("hooks")
    if hooks is None:
        hooks = {}
    if not isinstance(hooks, dict):
        return skip('"hooks" is not an object')
    ss = hooks.get("SessionStart")
    if ss is None:
        ss = []
    if not isinstance(ss, list):
        return skip('"hooks.SessionStart" is not a list')
    settings["hooks"] = hooks
    hooks["SessionStart"] = ss

    def ours(c):
        """An earlier registration of this shim: `bash <shim>`, which looks bash
        up on the harness PATH, or an older absolute bash. A `bash ` command that
        names the shim matches whatever shlex makes of it: an unquoted HOME with a
        space or a ' does not split into two words."""
        if c.startswith("bash ") and shim_name in c:
            return True
        try:
            argv = shlex.split(c)
        except ValueError:
            return False
        return (len(argv) == 2 and argv[1] == hs
                and (argv[0] == "bash" or argv[0].endswith("/bash")))

    # SessionStart hook: ours is rewritten in place; other hooks, and malformed
    # entries, are left alone.
    changed = False
    for e in ss:
        inner = e.get("hooks") if isinstance(e, dict) else None
        if not isinstance(inner, list):
            continue
        for h in inner:
            if (isinstance(h, dict) and isinstance(h.get("command"), str)
                    and ours(h["command"]) and h["command"] != cmd):
                h["command"] = cmd
                changed = True
    if not any("beads-superpowers" in json.dumps(e) for e in ss):
        ss.append({
            "matcher": "startup|clear|compact",
            "hooks": [{"type": "command", "command": cmd}]
        })
        changed = True
    return changed

OPS = {"unregister": unregister, "unremind": unremind, "register": register}

def create(sf, new):
    # register on a missing file: a new file (never one that appeared since),
    # removed again if it cannot be written and checked in full.
    try:
        os.makedirs(os.path.dirname(sf), exist_ok=True)
        fd = os.open(sf, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o666)
    except Exception:
        return 12
    try:
        put(fd, new)
        done = True
    except Exception:
        done = False
    if shut(fd) and done and intact(sf, new):
        return 0
    try:
        os.remove(sf)
    except Exception:
        return 1
    return 12

def main(op, prefix, sf, args):
    fresh = op == "register" and not os.path.exists(sf)
    try:
        if fresh:
            raw, settings = None, {}
        else:
            with open(sf, "rb") as f:
                raw = f.read()
            # Decoded as text, as json.load(open(sf)) decodes it, so a BOM or
            # a UTF-16/32 file is refused.
            settings = json.loads(io.TextIOWrapper(io.BytesIO(raw)).read())
        if not OPS[op](settings, sf, args):
            return 4
        new = (json.dumps(settings, indent=2) + "\n").encode()
    except Exception:
        # Unreadable, not valid JSON (empty included), or too deeply nested
        # to write back (RecursionError): nothing has been touched.
        return 3
    if fresh:
        return create(sf, new)
    # The file is rewritten in place (same inode, through any symlink), so its
    # owner, group, ACLs, xattrs and hard links are kept. Nothing is written
    # to it until a backup of the exact bytes parsed has been made, read back
    # and made durable. O_EXCL: a name that is already taken is not ours and
    # is never written or removed; the stamp has 1-second resolution, so a
    # taken name (an earlier op in the same second) moves on to the stamp
    # plus -1, -2 ... -99. The backup is 0600: it never carries more access
    # than the file.
    stamp = prefix + time.strftime("-%Y%m%d-%H%M%S")
    try:
        fd = os.open(sf, os.O_RDWR)  # a read-only file is refused here
    except Exception:
        return 9
    try:
        current = get(fd)
    except Exception:
        shut(fd)
        return 3
    if current != raw:
        shut(fd)
        return 11
    made = False
    try:
        for n in range(100):
            suffix = stamp if n == 0 else f"{stamp}-{n}"
            backup = f"{sf}.{suffix}"
            try:
                bfd = os.open(backup, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
                break
            except FileExistsError:
                continue
        else:
            raise OSError("every backup name is taken")
        made = True
        try:
            put(bfd, raw)
            flush_drive(bfd)
        except Exception:
            shut(bfd)
            raise
        if not shut(bfd) or not intact(backup, raw):
            raise OSError("backup not verified")
        sync_dir(backup)
        print(suffix, flush=True)
    except Exception:
        # Nothing was written to the file, so a failed close cannot matter.
        if made:
            try:
                os.remove(backup)
            except Exception:
                pass
        shut(fd)
        return 10
    try:
        put(fd, new)
        done = get(fd) == new
    except Exception:
        done = False
    if done:
        return 0 if shut(fd) else 8
    # Undo: the backup is removed only if writing the original back raised
    # nothing (write, truncate, fsync), it reads back byte-identical, and the
    # file closed cleanly. Anything else keeps the backup.
    try:
        put(fd, raw)
        undone = get(fd) == raw
    except Exception:
        undone = False
    if not shut(fd):
        return 8
    if not undone or not intact(sf, raw):
        return 5
    try:
        os.remove(backup)
    except Exception:
        return 7
    return 6

try:
    code = main(sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:])
except BaseException:
    code = 1
try:
    sys.stdout.flush()
except BaseException:
    pass
os._exit(code)
PYEOF
}

# settings_problem <rc> <file> <backup suffix> <what was not done> <next step>:
# prints the warning for a rewrite_settings exit code other than 0 and 4.
# A backup is named only if it is there now: a run stopped after removing it
# must not point at a file that does not exist.
settings_problem() {
  local rc="$1" f="$2" kept="$3" undone="$4" next="$5" copy="" msg
  if [ -n "$kept" ] && [ -f "$f.$kept" ]; then copy="$f.$kept"; fi
  if [ "$rc" = 3 ]; then
    msg="$f could not be read, or is not JSON the installer can parse and write back, so it was left unchanged: $undone. Fix the file or its permissions, then $next."
  elif [ "$rc" = 9 ]; then
    msg="$f could not be opened for writing (it may be read-only), so it was left unchanged: $undone. Fix its permissions, then $next."
  elif [ "$rc" = 10 ]; then
    msg="A backup of $f could not be made beside it (every backup name for this second was taken, or its directory is not writable or is out of space), so it was left unchanged: $undone. Fix the directory's permissions or free disk space, then $next."
  elif [ "$rc" = 11 ]; then
    msg="$f changed while the installer was updating it, so it was left unchanged: $undone. Make sure nothing else is writing it, then $next."
  elif [ "$rc" = 12 ]; then
    msg="$f does not exist and could not be created, so nothing was written: $undone. Fix its directory's permissions or free disk space, then $next."
  elif [ "$rc" = 6 ] || [ "$rc" = 7 ]; then
    msg="$f could not be rewritten, so its original contents were restored and checked byte-for-byte; its contents were left unchanged: $undone."
    if [ "$rc" = 7 ] && [ -n "$copy" ]; then
      msg="$msg An identical copy of the file remains at $copy because it could not be deleted; you can delete it."
    fi
    msg="$msg Fix the file, its permissions or free disk space, then $next."
  elif [ "$rc" = 5 ] && [ -n "$copy" ]; then
    msg="$f could not be rewritten, and its original contents could not be restored or the restore could not be confirmed: $undone. The original is kept in $copy; copy it back over $f, then $next."
  elif [ "$rc" = 8 ] && [ -n "$copy" ]; then
    msg="$f was written but closing it failed, so its contents may have changed. Its previous contents are kept in $copy. Check the file; if it is damaged, copy that backup back over it, then $next."
  else
    msg="Updating $f stopped unexpectedly: check it, then $next."
    if [ -n "$copy" ]; then msg="$msg A copy of its previous contents was saved in $copy."; fi
  fi
  printf '%s\n' "$msg"
}

register_hook() {
  local rc=0 kept=""
  kept=$(rewrite_settings register backup "$SETTINGS_FILE" "$HOOK_SCRIPT" "$HOOK_BASH") || rc=$?
  if [ -n "$kept" ] && [ -f "$SETTINGS_FILE.$kept" ]; then SETTINGS_BACKUP="$SETTINGS_FILE.$kept"; fi
  if [ "$rc" != 0 ] && [ "$rc" != 4 ]; then
    # Said now and again in the summary.
    SETTINGS_WARNING=$(settings_problem "$rc" "$SETTINGS_FILE" "$kept" "the SessionStart hook was NOT registered" "re-run the installer")
    printf 'beads-superpowers: %s\n' "$SETTINGS_WARNING" >&2
    return 3
  fi
  return 0
}

cleanup_stale_reminder() {
  # ADR-0039 migration: remove UserPromptSubmit hooks whose command references
  # superpowers-reminder. Structured parser only; narrow match; backup; foreign
  # hooks and malformed entries preserved; skip with warning if python3 is
  # unavailable. $2: the step that retries it.
  local settings="$1" next="${2:-re-run the installer}" rc=0 kept=""
  [ -f "$settings" ] || return 0
  grep -q "superpowers-reminder" "$settings" 2>/dev/null || return 0
  if [ "$HAS_PYTHON3" = 0 ]; then
    warn "python3 not found — cannot clean the stale UserPromptSubmit hook"
    warn "Manual fix: remove the UserPromptSubmit entry referencing superpowers-reminder.sh from $settings"
    return 0
  fi
  kept=$(rewrite_settings unremind bak "$settings") || rc=$?
  if [ "$rc" = 0 ]; then
    success "Removed stale UserPromptSubmit (superpowers-reminder) entry from ${settings/$HOME/\~}"
  elif [ "$rc" != 4 ]; then
    warn "$(settings_problem "$rc" "$settings" "$kept" "the stale UserPromptSubmit hook was not cleaned" "$next")"
  fi
}

# --- Phase 4: Verify ---
do_verify() {
  local count md
  count=$(find "$SKILLS_DIR" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')
  md=$(find "$SKILLS_DIR" -maxdepth 2 -name SKILL.md 2>/dev/null | wc -l | tr -d ' ')
  if [ "$count" -gt 0 ] && [ "$count" = "$md" ]; then
    success "Skill count: $count"
  else
    warn "Skill dir/SKILL.md mismatch: $count dirs vs $md SKILL.md files"
  fi

  # Hook checks only for non-plugin tiers (plugin manages its own hooks)
  if [ "$INSTALL_TIER" != "plugin" ]; then
    local verify_bash="$HOOK_BASH"
    if [ -z "$verify_bash" ]; then verify_bash=$(hook_bash) || verify_bash=""; fi
    if [ -f "$HOOK_SCRIPT" ] && [ -n "$verify_bash" ] && "$verify_bash" "$HOOK_SCRIPT" 2>/dev/null | python3 -I -m json.tool > /dev/null 2>&1; then
      success "Hook produces valid JSON"
    else
      warn "Hook did not produce valid JSON — check $HOOK_SCRIPT"
    fi

    # Only our current form counts: the command register_hook writes. A
    # pre-fix `bash <shim>` it could not rewrite does not.
    if [ -f "$SETTINGS_FILE" ] && [ -n "$verify_bash" ] && python3 -I -c '
import json, shlex, sys
d = json.load(open(sys.argv[1]))
cmd = shlex.quote(sys.argv[2]) + " " + shlex.quote(sys.argv[3])
found = any(isinstance(h, dict) and h.get("command") == cmd
            for e in d["hooks"]["SessionStart"]
            if isinstance(e, dict) and isinstance(e.get("hooks"), list)
            for h in e["hooks"])
sys.exit(0 if found else 1)
' "$SETTINGS_FILE" "$verify_bash" "$HOOK_SCRIPT" 2>/dev/null; then
      success "Hook registered in settings.json"
    else
      warn "Current hook registration not found in settings.json"
    fi
  fi

  if [ -f "$VERSION_FILE" ]; then
    success "Version file: $(cat "$VERSION_FILE")"
  fi
}

# --- Phase 5: Next Steps ---
print_next_steps() {
  local count
  count=$(find "$SKILLS_DIR" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')
  if [ -n "$SETTINGS_WARNING" ]; then
    echo
    warn "$SETTINGS_WARNING"
  fi
  echo
  success "beads-superpowers v$VERSION installed ($count skills via $INSTALL_TIER)"
  echo
  echo "Next steps:"
  echo "  1. Restart Claude Code (or start a new session) to activate skills"
  echo "  2. Run /skills to verify — the beads-superpowers skills should be available"
  if [ "$HAS_BEADS" != true ]; then
    echo
    echo "  3. Install beads for persistent task tracking:"
    echo "       brew install beads          # macOS (Homebrew)"
    echo "       npm install -g @beads/bd   # any platform (npm)"
    echo "  4. In each project: bd init --skip-agents"
  fi
  if [ "$HAS_CODEX" = 1 ]; then
    echo
    printf '  %bCodex CLI:%b\n' "${BOLD}" "${NC}"
    echo "    Add to ~/.codex/config.toml:"
    echo "      [features]"
    echo "      codex_hooks = true"
  fi
  if [ "$HAS_OPENCODE" = 1 ]; then
    echo
    printf '  %bOpenCode:%b\n' "${BOLD}" "${NC}"
    echo "    Install via the git plugin spec in opencode.json — see .opencode/INSTALL.md."
  fi
  echo
  if [ "$HAS_COPILOT" = 1 ]; then info "Copilot CLI detected — native install: copilot plugin marketplace add DollarDill/beads-superpowers && copilot plugin install beads-superpowers@beads-superpowers-marketplace"; fi
  if [ "$HAS_CURSOR" = 1 ]; then info "Cursor detected — native install: /add-plugin beads-superpowers (in Cursor Agent)"; fi
  if [ "$HAS_DROID" = 1 ]; then info "Factory Droid detected — native: droid plugin marketplace add https://github.com/DollarDill/beads-superpowers && droid plugin install beads-superpowers@beads-superpowers-marketplace"; fi
  if [ "$HAS_AGY" = 1 ]; then info "Antigravity detected — native install: agy plugin install https://github.com/DollarDill/beads-superpowers"; fi
  if [ "$HAS_KIMI" = 1 ]; then info "Kimi Code detected — native install: /plugins install https://github.com/DollarDill/beads-superpowers"; fi
  if [ "$HAS_PI" = 1 ]; then info "Pi detected — native install: pi install git:github.com/DollarDill/beads-superpowers"; fi
  if [ "$HAS_GEMINI" = 1 ]; then info "Gemini CLI detected — native install: gemini extensions install https://github.com/DollarDill/beads-superpowers"; fi
  if [ "$HAS_DEVIN" = 1 ]; then info "Devin CLI detected — native install: devin plugins install DollarDill/beads-superpowers"; fi
  if [ "$HAS_HERMES" = 1 ]; then info "Hermes Agent detected — native install: hermes plugins install DollarDill/beads-superpowers"; fi
}

# --- Uninstall ---
do_uninstall() {
  info "Uninstalling beads-superpowers..."

  local installed_tier="tarball"
  if [ -f "$VERSION_FILE" ]; then
    local installed
    installed=$(cat "$VERSION_FILE" 2>/dev/null || echo "unknown")
    installed_tier="${installed#*:}"
    [ "$installed_tier" = "$installed" ] && installed_tier="tarball"
  fi

  case "$installed_tier" in
    plugin)
      claude plugin uninstall beads-superpowers@beads-superpowers-marketplace 2>/dev/null || true
      codex plugin uninstall beads-superpowers@beads-superpowers-marketplace 2>/dev/null || true
      ;;
    npx|tarball|git|local)
      local removed=0
      for skill in "${KNOWN_SKILLS[@]}"; do
        if [ -d "$SKILLS_DIR/$skill" ]; then
          rm -rf "${SKILLS_DIR:?}/$skill"
          removed=$((removed + 1))
        fi
      done
      info "Removed $removed skill directories"

      for agent in "${KNOWN_AGENTS[@]}"; do
        [ -f "$AGENTS_DIR/$agent.md" ] && rm -f "$AGENTS_DIR/$agent.md"
      done
      info "Removed agent definitions"

      rm -f "$HOOK_SCRIPT" "$HOOKS_DIR/beads-superpowers-reminder.sh"
      rm -rf "$HOOKS_DIR/beads-superpowers"
      info "Removed hook scripts"

      if [ -e "$SETTINGS_FILE" ]; then
        if command -v python3 >/dev/null 2>&1; then
          local rc=0 kept=""
          kept=$(rewrite_settings unregister backup "$SETTINGS_FILE") || rc=$?
          if [ "$rc" = 0 ]; then
            info "Removed hooks from settings.json"
          elif [ "$rc" != 4 ]; then
            warn "$(settings_problem "$rc" "$SETTINGS_FILE" "$kept" "the beads-superpowers hook entries were NOT removed" "re-run --uninstall")"
          fi
        else
          warn "python3 not found — the beads-superpowers hook entries in $SETTINGS_FILE were NOT removed"
          warn "Manual fix: delete every SessionStart and UserPromptSubmit entry whose command contains beads-superpowers from $SETTINGS_FILE, or re-run --uninstall once python3 is available"
        fi
      fi
      ;;
  esac

  # ADR-0039 migration: clean up any stale reminder registration/file, regardless of tier
  cleanup_stale_reminder "$SETTINGS_FILE" "re-run --uninstall"
  rm -f "$HOOKS_DIR/beads-superpowers-reminder.sh"

  uninstall_codex_support
  uninstall_opencode_support
  cleanup_legacy_skills

  rm -f "$VERSION_FILE"
  success "beads-superpowers uninstalled"
}

# --- Dry Run ---
print_dry_run() {
  echo
  printf "${BOLD}beads-superpowers v%s installer (dry run)${NC}\n" "$VERSION"
  echo
  echo "Would install the skill suite using the best available method:"
  if [ "$HAS_CLAUDE" = 1 ] || [ "$HAS_CODEX" = 1 ]; then
    echo "  1. Plugin system (Claude Code / Codex)"
  fi
  [ "$HAS_NPX" = 1 ] && echo "  2. npx skills add"
  echo "  3. Direct download (tarball / git clone)"
  if [ "$HAS_CODEX" = 1 ]; then
    echo "  + Codex CLI skills"
  fi
  if [ "$HAS_OPENCODE" = 1 ]; then
    echo "  (OpenCode: see .opencode/INSTALL.md — git plugin spec, not installed by this script)"
  fi
  echo
  echo "No files were modified."
}

# --- Test Mode ---
do_test() {
  local test_home="/tmp/beads-superpowers-test" test_bash
  if ! test_bash=$(hook_bash); then
    error "no usable bash outside the project was found on PATH"
    exit 1
  fi
  rm -rf "$test_home"

  info "Test mode: installing to $test_home/"
  echo

  # Re-run ourselves with overridden HOME, --yes, and --version to force Tier 3 (tarball).
  # --version skips Tiers 1-2, which don't install to $SKILLS_DIR (plugin goes to cache).
  # --with-yegge (when given) is forwarded so --test verifies whichever mode was requested.
  local extra_flags=""
  if [ "$FLAG_WITH_YEGGE" = true ]; then extra_flags="--with-yegge"; fi
  # shellcheck disable=SC2086  # word splitting intentional: optional flag
  BEADS_SUPERPOWERS_SKILLS_DIR="$test_home/skills" HOME="$test_home" "$test_bash" "$0" --yes --version "$FALLBACK_VERSION" $extra_flags

  echo
  info "Running verification checks..."
  local pass=0 fail=0

  # Check skill count
  local count
  count=$(find "$test_home/skills" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')
  if [ "$count" -ge 20 ]; then
    success "Skills installed: $count"; pass=$((pass + 1))
  else
    error "Skills installed: $count (expected >= 20)"; fail=$((fail + 1))
  fi

  # Check SessionStart hook
  if "$test_bash" "$test_home/.claude/hooks/beads-superpowers-session-start.sh" 2>/dev/null | python3 -I -m json.tool > /dev/null 2>&1; then
    success "SessionStart hook: valid JSON"; pass=$((pass + 1))
  else
    error "SessionStart hook: invalid JSON"; fail=$((fail + 1))
  fi

  # ADR-0039: fresh install must not write a reminder script or register UserPromptSubmit
  if [ -f "$test_home/.claude/hooks/beads-superpowers-reminder.sh" ]; then
    error "Fresh install wrote the reminder script (should not exist)"; fail=$((fail + 1))
  else
    success "Fresh install: no reminder script"; pass=$((pass + 1))
  fi

  # Check settings.json
  if python3 -I -c '
import json, sys
d=json.load(open(sys.argv[1]))
assert d["hooks"]["SessionStart"]
assert "UserPromptSubmit" not in d.get("hooks", {})
' "$test_home/.claude/settings.json" 2>/dev/null; then
    success "settings.json: SessionStart registered, no UserPromptSubmit"; pass=$((pass + 1))
  else
    error "settings.json: SessionStart missing or UserPromptSubmit present"; fail=$((fail + 1))
  fi

  # Check agents — default: NOT installed; --with-yegge: installed (opt-in)
  local agents_ok=true
  for agent in "${KNOWN_AGENTS[@]}"; do
    if [ "$FLAG_WITH_YEGGE" = true ]; then
      if [ ! -f "$test_home/.claude/agents/$agent.md" ]; then agents_ok=false; break; fi
    else
      if [ -e "$test_home/.claude/agents/$agent.md" ]; then agents_ok=false; break; fi
    fi
  done
  if [ "$agents_ok" = true ]; then
    if [ "$FLAG_WITH_YEGGE" = true ]; then
      success "Agents installed (--with-yegge): yegge"
    else
      success "Agents not installed by default"
    fi
    pass=$((pass + 1))
  else
    if [ "$FLAG_WITH_YEGGE" = true ]; then
      error "Agents missing despite --with-yegge"
    else
      error "Agents installed without --with-yegge"
    fi
    fail=$((fail + 1))
  fi

  # cleanup_stale_reminder: stale "ours" entry removed, foreign hook preserved, backup written
  local cleanup_settings="$test_home/cleanup-settings.json"
  cat > "$cleanup_settings" << 'CLEANUPEOF'
{
  "hooks": {
    "UserPromptSubmit": [
      {"matcher": "", "hooks": [
        {"type": "command", "command": "bash /home/user/.claude/hooks/beads-superpowers-reminder.sh"},
        {"type": "command", "command": "bash /home/user/.claude/hooks/somebody-elses-hook.sh"}
      ]}
    ]
  }
}
CLEANUPEOF
  cleanup_stale_reminder "$cleanup_settings"
  if grep -q "superpowers-reminder" "$cleanup_settings"; then
    error "cleanup_stale_reminder: stale entry survived cleanup"; fail=$((fail + 1))
  elif ! grep -q "somebody-elses-hook" "$cleanup_settings"; then
    error "cleanup_stale_reminder: foreign hook was deleted"; fail=$((fail + 1))
  elif ! ls "${cleanup_settings}".bak-* > /dev/null 2>&1; then
    error "cleanup_stale_reminder: no timestamped backup written"; fail=$((fail + 1))
  else
    success "cleanup_stale_reminder: stale removed, foreign preserved, backup written"; pass=$((pass + 1))
  fi

  # cleanup_stale_reminder: skip with warning when python3 is unavailable, file untouched
  local nopython_settings="$test_home/nopython-settings.json"
  cat > "$nopython_settings" << 'NOPYEOF'
{
  "hooks": {
    "UserPromptSubmit": [
      {"matcher": "", "hooks": [
        {"type": "command", "command": "bash /home/user/.claude/hooks/beads-superpowers-reminder.sh"}
      ]}
    ]
  }
}
NOPYEOF
  local before after cleanup_output saved_has_python3="$HAS_PYTHON3"
  before=$(cat "$nopython_settings")
  HAS_PYTHON3=0
  cleanup_output=$(cleanup_stale_reminder "$nopython_settings" 2>&1)
  HAS_PYTHON3="$saved_has_python3"
  after=$(cat "$nopython_settings")
  if [ "$before" != "$after" ]; then
    error "cleanup_stale_reminder: modified settings without python3"; fail=$((fail + 1))
  elif ! echo "$cleanup_output" | grep -qi "manual fix"; then
    error "cleanup_stale_reminder: no manual-fix warning printed"; fail=$((fail + 1))
  else
    success "cleanup_stale_reminder: skip-with-warning without python3"; pass=$((pass + 1))
  fi

  # Test uninstall
  BEADS_SUPERPOWERS_SKILLS_DIR="$test_home/skills" HOME="$test_home" "$test_bash" "$0" --uninstall 2>&1

  if [ ! -f "$test_home/.claude/hooks/beads-superpowers-session-start.sh" ] && \
     [ ! -f "$test_home/.claude/hooks/beads-superpowers-reminder.sh" ] && \
     [ ! -f "$test_home/.claude/agents/yegge.md" ]; then
    success "Uninstall: hooks and agents removed"; pass=$((pass + 1))
  else
    error "Uninstall: hooks still exist"; fail=$((fail + 1))
  fi

  # Cleanup
  rm -rf "$test_home"

  echo
  if [ "$fail" -eq 0 ]; then
    success "All $pass checks passed"
  else
    error "$fail checks failed, $pass passed"
    exit 1
  fi
}

# --- Main ---
main() {
  parse_flags "$@"
  detect_tools

  # Handle test mode — runs install + verify + uninstall in temp dir
  if [ "$FLAG_TEST" = true ]; then
    do_test
    exit 0
  fi

  # Handle uninstall early — before version resolution or existing-install detection
  if [ "$FLAG_UNINSTALL" = true ]; then
    do_uninstall
    exit 0
  fi

  detect_upstream_conflict
  resolve_version

  # Handle dry-run before existing-install detection (which may exit 0)
  if [ "$FLAG_DRY_RUN" = true ]; then
    print_dry_run
    exit 0
  fi

  detect_existing_install

  print_consent
  wait_for_consent
  do_install
  do_verify
  print_next_steps
}

main "$@"
