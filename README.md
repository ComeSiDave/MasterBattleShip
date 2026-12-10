# MasterBattleShip

Turn-based naval battle with reflecting radar rays, limited ammo and grids that grow from 2D to 4D. Web and mobile, built with Godot 4.7 (GDScript).

## Docs
- [White paper, level 0](docs/00-whitepaper-livello0.md)
- [Roadmap M0–M8, weapons and N-D grid](docs/01-roadmap-M0-M7.md)

## Develop
- Open `game/project.godot` with Godot 4.7.x (standard, not .NET).
- Run tests: `godot --headless --path game -s res://tests/run_tests.gd`
- Every push to `main` runs the tests and deploys the web build to GitHub Pages.
