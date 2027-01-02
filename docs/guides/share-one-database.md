---
sidebar:
  order: 5
description: Keep one list of tasks and memories across your machines, in a private repository that is separate from your code.
---

# Share one database

Use this to see the same tasks and memories on every machine. You end with a private repository that holds them, apart from your code.

![This machine pushes tasks to a private task repository, and code to the code repository. Your other machine clones the code, which holds the address of the task repository, then copies the tasks](../assets/guides/share-one-database.svg)

> [!WARNING]
> Keep the task repository private. Its history keeps every task, even the ones you delete.

## On this machine

1. Create a private repository with a first commit. An empty one does not work.

   ```bash
   gh repo create you/your-project-beads --private --add-readme
   ```

2. In your project, add it and send your tasks:

   ```bash
   bd dolt remote add origin git+ssh://git@github.com/you/your-project-beads.git
   bd dolt push
   ```

3. Commit its address, so that your other machines can find it:

   ```bash
   git add .beads/config.yaml
   git commit -m "Share the task database"
   git push
   ```

Anyone who can read your code can see this address. They cannot open the repository.

## On your other machine

1. [Install bd and the plugin](../../INSTALL.md), with the same version of bd.
2. Clone your project, then copy the tasks:

   ```bash
   git clone git@github.com:you/your-project.git
   cd your-project
   bd bootstrap
   ```

Do not run `bd init` here. It starts a second, separate database.

> [!WARNING]
> Use the same version of bd as your other machines. A newer bd changes its copy of the tasks, and prints `auto-applying`. If you then push, your other machines cannot open the tasks until they have the newer bd too. To go back before a push, install the older bd, move `.beads` away, run `git restore .beads`, and run `bd bootstrap` again. Tasks that you added since are only in the folder that you moved.

## Each day

- Start with `bd dolt pull`.
- End with `bd dolt push`. The agent does this when it finishes a piece of work, if you agreed to a push.

If a push or a pull fails, ask your agent to use the `project-init` skill. It backs up before it repairs.

## Check it worked

Run `bd list` on both machines. You see the same tasks.

## Undo it

```bash
bd dolt remote remove origin
```

Your tasks stay on this machine. Commit `.beads/config.yaml` again, then delete the repository on GitHub.
