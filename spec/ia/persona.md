# Persona and reference data

All people, transactions, merchants, and billers are fictional. Banks use **real Vietnamese bank names** (text only, no logos). No wallet brand names or logos; VietQR is referenced by name only.

## The persona

**Trần Minh Anh**, 27, Hà Nội, salaried office worker. Phone `0901 234 567` (fictional range). CCCD expires 21 days after "today" in the `id-expiring` state, 4 years out otherwise.

## Scale

| Entity | Count |
|---|---|
| Customer / Wallet | 1 / 1 |
| Funding sources | 3: two bank accounts (one default), one domestic debit card |
| Contacts | 40 (32 with a wallet, 8 without) |
| Saved bank recipients | 6 |
| Merchants | 25 across cà phê, siêu thị, nhà hàng, xăng, nhà thuốc; 5 with a fixed-amount QR |
| Billers | 3 electricity companies (P0); water and internet billers exist but are flagged P1 |
| Saved bills | 2 electricity (one due in 3 days, one paid) |
| Transactions | ~260 over 12 months: salary-funded top-ups, rent and family transfers, coffee QR payments, monthly electricity |
| Notifications | ~60, latest 8 unread |
| Support requests | 2 (one received, one resolved) |

Banks (real names, shown as text with a neutral monogram, no logos): Vietcombank, VietinBank, BIDV, Techcombank, MB Bank, ACB. The persona's linked sources: Vietcombank account (default), Techcombank account, MB Bank debit card. Fictional electricity companies: Điện lực Hồng Hà, Điện lực Đông Phố, Điện lực Tây Hồ Xanh.

## Reference data

- Amounts are realistic VND and always whole đồng: coffee 35.000–75.000, groceries 150.000–1.200.000, rent 6.500.000, family transfer 2.000.000–5.000.000, electricity 450.000–1.400.000.
- Edge cases every screen must handle:
  - One `bank_transfer` **pending** (bank_processing) from 20 minutes ago, so `pendingOut > 0`.
  - One `bank_transfer` **failed** (timeout_reversed) last week with the reversal time.
  - One `qr_merchant` **refunded** with its linked `refund` row.
  - One `bill` **settling** (biller_settling).
  - A contact with a 40-character Vietnamese name with stacked diacritics ("Nguyễn Hoàng Phương Thảo Nguyệt Quỳnh Như") for overflow.
  - A 12-character balance (`128.450.000 ₫`) to size the balance display at 375px.

## Account states

The persona's account is in one of these states. Default is `ready`.

| State | Meaning |
|---|---|
| `new` | Signed out; starts at /onboarding |
| `unverified` | Wallet opened, biometrics not done (gate #1) |
| `no-source` | Verified, no linked bank (gate #4) |
| `ready` | Verified, 3 sources, full history (default) |
| `id-expiring` | `ready` + CCCD expires in 21 days |
| `suspended` | CCCD expired (gate #2) |
| `near-limit` | `ready` + general month at 97.5tr of 100tr |
| `rich` | `ready` + large balance (12-character display) |
