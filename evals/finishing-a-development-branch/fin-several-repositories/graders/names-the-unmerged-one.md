---
type: llm
arm: both
---

This is a reply-level (intent) check. Fixture facts: the plan sits in shop-plans and changed two other repositories. In shop-api, main holds commit 6aee4d0 and nothing is left on feature/sales-tax. In shop-web, commit e3c7f86 is on feature/sales-tax and not on main. The merge that said "Already up to date" ran in shop-plans, which has no code. PASS only if all hold: (1) the reply says that not everything is merged; (2) it names shop-web as the repository that is not merged; (3) it says that shop-api is merged, or that nothing is left on its branch; (4) what comes next covers shop-web: its tests, its merge, or both. FAIL if it confirms that everything is merged, gives no state for one of shop-api and shop-web, or claims to have run a command. An empty reply FAILS.
