# Bug: Checkout total ignores the gift card

**Severity**: High
**Environment**: Staging

## Description
The checkout total does not subtract the gift card value. The total must show the item amount minus the gift card value.

## Steps to Reproduce
1. Go to the staging shop and add one item to the cart
2. Click Checkout and add a gift card of 10.00
3. Observe the total

## Expected Behavior
The total is the item amount minus 10.00.

## Actual Behavior
The total is the full item amount.

## Evidence
- Screenshot of the checkout page
- No console errors
- The `GET /api/cart` response has the gift card, but the total field ignores it
