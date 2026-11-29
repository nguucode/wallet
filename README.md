# Wallet

E-wallet prototype for the Vietnamese market. Flutter (Cupertino, iOS 27 look, iPhone 17 402×874), iOS + web, front-end with mock data only. The web build runs at https://wallet.ontheshore.biz and inside the prototype hub https://app.ontheshore.biz. Status and decisions live in the vault (`10-projects/wallet/_context.md`).

```
spec/ia/          information architecture: sitemap.yaml, object-model.md, rules.md, persona.md
lib/              app (main.dart: hub contract + shell, theme.dart: tokens, Inter on web)
web/_headers      only the hub may frame the app; noindex
wrangler.jsonc    Cloudflare Workers static assets, custom domain wallet.ontheshore.biz
```

- Run on iOS: `flutter run -d "iPhone 17"`
- Web preview: `flutter build web --release`, then the `web` config in `.claude/launch.json` (port 5318); add `?frame=1` to see it as the hub does (62/34 insets).
- Deploy: `flutter build web --release && npx wrangler@4 deploy`
- Hub: add `{ "id": "wallet", "name": "Wallet", "url": "https://wallet.ontheshore.biz/" }` to `mobile-apps/site/apps.json`.
