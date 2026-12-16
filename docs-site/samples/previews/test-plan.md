# Test Plan: Saved addresses

## Overview
This plan tests the saved addresses feature on the checkout page. A shopper can save an address and use it again.

## Scope
- In scope: add, edit and delete an address; pick a saved address at checkout
- Out of scope: address validation by the delivery partner

## Test Cases

### Happy Path
| ID | Scenario | Steps | Expected |
|----|----------|-------|----------|
| TC-001 | Save a new address | Open the address book, fill the form, click Save | The address shows in the list |
| TC-002 | Use a saved address | Open checkout, pick the saved address | The delivery fields show the address |

### Edge Cases
| ID | Scenario | Steps | Expected |
|----|----------|-------|----------|
| TC-003 | Ten saved addresses | Save ten addresses, then open checkout | All ten show in the list |

### Error Cases
| ID | Scenario | Steps | Expected |
|----|----------|-------|----------|
| TC-004 | Empty city field | Fill the form without a city, click Save | An error shows under the city field |

## Automation
- Unit tests: 80% coverage for the address rules
- Integration tests: the address API routes
- E2E tests: save an address and use it at checkout
