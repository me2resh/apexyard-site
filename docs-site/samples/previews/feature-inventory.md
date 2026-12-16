# sample-shop: Feature Inventory

**Date**: 2026-12-16
**Scanner**: `/extract-features` (apexyard)
**Scope**: workspace/sample-shop
**Stack detected**: TypeScript, a Node web framework, a SQL database

## Coverage scope

**Walked**:
- `api/`, `web/`, `jobs/`, `tests/`, `docs/`

**Skipped** (vendored / generated / fixtures):
- `node_modules/`, `dist/`, `tests/fixtures/`

**Axes that produced findings**:
- HTTP routes (3 items), data models (3 items), async jobs (1 item), test names (5 items), UI screens (2 items), documented features (2 items)

## Consolidated feature matrix

| # | Feature | Surface | Status | Source | Notes |
|---|---------|---------|--------|--------|-------|
| 1 | Checkout | API + UI + Job | Active | route + test + UI + job | POST `/api/orders`; starts the receipt job |
| 2 | Saved addresses | API + UI | Active | route + UI | No test found |
| 3 | Gift cards | Docs | Documented but not in code | docs | The README names it. No code found. |

## Per-axis findings

### HTTP routes / entry points (3)

| Method | Path | Handler | File | Notes |
|--------|------|---------|------|-------|
| GET | /api/cart | getCart | api/cart.ts | |
| POST | /api/orders | createOrder | api/orders.ts | Needs a session |
| GET | /api/addresses | listAddresses | api/addresses.ts | |

### Data models / DB schema (3)

| Model | Table | Fields | Relations | File |
|-------|-------|--------|-----------|------|
| Cart | carts | id, items, total | has many items | db/schema.sql |
| Order | orders | id, cart_id, status, total | belongs to cart | db/schema.sql |
| Address | addresses | id, user_id, line1, city | belongs to user | db/schema.sql |

### Async jobs / queue handlers (1)

| Job | Trigger | Handler | File |
|-----|---------|---------|------|
| Send receipt | order created | sendReceipt | jobs/send-receipt.ts |

### Test names (5)

#### `tests/orders.test.ts`
- Order creation › creates an order with a valid cart › returns 201
- Order creation › rejects an empty cart › returns 400
- Order creation › starts the receipt job

### UI screens / forms / interactions (2)

| Route | Component | Fields | File |
|-------|-----------|--------|------|
| /checkout | CheckoutPage | address, card | web/checkout/page.tsx |
| /account/addresses | AddressBook | line1, city | web/account/addresses.tsx |

### Documented features (2)

| Title | Source | Description |
|-------|--------|-------------|
| Checkout | README.md | Buy the items in the cart |
| Gift cards | README.md | Pay with a gift card |

## Coverage gaps

The scanner could **not** find these. A person must examine the code or speak with the team:

- **Business rules in the code**: for example, discount rules.
- **Permissions**: which role can do which action.

## Recommended next steps

1. **Examine the matrix with the previous owner.**
2. **Write one user story for each matrix row.**

## Open questions

- The `createOrder` route uses a session check. The scanner did not find where the session starts.
