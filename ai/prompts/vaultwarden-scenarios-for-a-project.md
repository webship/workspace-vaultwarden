Write webship-js scenarios for a Vaultwarden project of the workspace: its accounts, its vault and its admin panel.

The launch command below is for Claude Code, the default; the text between the triple quotes can be given to another AI CLI as it is.

```
claude --permission-mode bypassPermissions """
Write webship-js scenarios for the Vaultwarden project <name> in this sites folder
# ~/workspace/<dev|test|sandboxes|demos> · container-based (DDEV by default) · never print the admin token or a master password
# the book Automated Functional Testing Recipes first (its README.md, then the matching chapter), from .claude/automated-functional-testing-recipes/ in the project, ~/.claude/automated-functional-testing-recipes/ or https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes

1. bash cmd-tools-testing.sh <name>   (when it has no cucumber.js yet)
2. Read the skill vaultwarden-scenarios for the phrases
3. Write tests/features/<subject>.feature: what a person does in the vault, and what it refuses; delete what you add
4. bash cmd-tools-testing.sh <name> --run --path tests/features/<subject>.feature, until it passes twice

Report the scenarios, what they check, and what passed.
"""
```
