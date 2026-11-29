# Wallet — information architecture

Wallet is an e-wallet product for the Vietnamese market: one persona, two layouts (web ≥ 1024px, app shell < 1024px) on one route tree. This repo holds only its information architecture; status and decisions live in the vault (`10-projects/wallet/_context.md`).

```
spec/ia/sitemap.yaml      routes, nav for both layouts, flow steps, overlays
spec/ia/object-model.md   glossary (code term ↔ UI label), objects, enums, transaction state machine
spec/ia/rules.md          law-as-UI rules, gates, limits, step-up, fees, conventions
spec/ia/persona.md        persona, reference data, edge cases, account states
```
