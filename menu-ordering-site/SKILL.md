---
name: menu-ordering-site
description: Build a menu listing and ordering website with a customer landing page and an admin dashboard, using a light peach and mint design system. Use when asked to create a menu app, food ordering site, or an admin-managed item list where customers order with name, phone number and delivery place.
---

# Menu ordering site

Build a two-part web app: a public landing page where customers order, and an admin dashboard where the owner manages menu items and reviews orders. Follow this design system exactly.

## Stack

Use the stack the user names. If none is named, ask once before writing code. Keep the design tokens, pages, data model and behavior below the same in any stack.

## Design tokens

Define these as CSS variables on `:root`. Never hard-code colors in components.

| Token | Value | Use |
|---|---|---|
| `--bg` | `#fff1e8` | Customer page background only |
| `--primary` | `#8fd9b6` | Buttons, selected chips, active nav item, highlights |
| `--on-primary` | `#17201c` | Text and icons on primary (dark, for contrast) |
| `--surface` | `#ffffff` | Cards, admin pages, sidebar, inputs, tables |
| `--tint` | primary mixed 22% into surface | Image placeholders, badges, active nav background |
| `--ink` | `#17201c` | Body text |
| `--mute` | `#5d6a63` | Secondary text |
| `--line` | `#dfe3dc` | Borders and dividers |
| `--warn` | `#f2b705` | "New" order badge |
| `--danger` | `#b3261e` | Errors and delete |

Rules:
- Light theme only. Do not add dark mode or follow the device color scheme. Set `color-scheme: light`.
- The customer page uses `--bg`. The admin dashboard uses plain white (`--surface`) for the page, sidebar and inputs. Do not tint the admin background.
- Primary is a light color, so text on primary is always `--on-primary`, never white.
- Do not use dark or saturated primary colors, gradients or heavy shadows. Separate areas with 1px `--line` borders.

## Typography

- Headings: Bricolage Grotesque, 500 or 700. Body and UI: Figtree, 400 to 600. Load from Google Fonts with fallback stacks (`Georgia, sans-serif` and `system-ui, sans-serif`).
- Use sentence case everywhere. No all-caps labels.
- Body 16px, line height 1.5. Keep text lines under 80 characters.

## Shape and spacing

- Radius: 14px for cards, 10px for buttons and inputs, 99px for chips and badges.
- Spacing scale: 4, 8, 12, 16, 24, 48.
- Content max width 1100px, centered, 16px side padding.

## Pages

### Customer landing page (`/`)
- Top row: restaurant name on the left, an "Open for orders" badge on the right.
- Hero: a short headline and one sentence of explanation.
- Category chips filter the menu (All plus one chip per category that has available items).
- Menu grid: cards with image (or emoji placeholder on `--tint`), name, category badge, one-line description, price and an Add button.
- Order panel: a right-hand column on desktop, below the menu on screens under 820px. It shows lines with quantity controls, the total, and the order form.
- Order form fields, all required:
  - Name (at least 2 characters)
  - Phone number (at least 9 digits)
  - Delivery place (at least 3 characters)
- "Place order" is disabled while the order is empty. On success, show "Order #N received" with the customer's name and phone number, and clear the form.
- Show only items marked available.

### Admin dashboard (`/admin`)
- Left sidebar with two entries: Orders (with a count of new orders) and Menu items. On narrow screens the sidebar becomes a horizontal bar at the top.
- **Orders page:**
  - Summary boxes: total orders, new, preparing, delivered revenue.
  - Status filter chips: All, New, Preparing, Delivered, Cancelled.
  - Table columns: order number, customer, phone, delivery place, items, total, status.
  - Status is a dropdown per row. The table scrolls horizontally on small screens.
- **Menu items page:**
  - Add form: name, category, price, icon or image, description.
  - List with a hide/show availability toggle and a Delete button per item.
- Admin routes need authentication. In a prototype, a simple login screen is acceptable. Never leave admin routes open in production.

## Data model

- `MenuItem`: id, name, category, price, description, image or icon, available (boolean)
- `Order`: id, customerName, phone, deliveryPlace, status (`new`, `preparing`, `delivered`, `cancelled`), createdAt
- `OrderLine`: orderId, itemName, quantity, unitPrice (copy name and price at order time so later edits do not change past orders)

Order total is the sum of quantity times unit price, calculated on the server.

## Behavior rules

- Orders created on the landing page appear in the admin Orders list with status `new`.
- Hiding an item removes it from the customer menu and from any open cart.
- Validate on both client and server. Show the error under the field, in `--danger`, with a message that says how to fix it (for example "Enter a phone number with at least 9 digits.").
- Empty states say what to do next, for example "Your order is empty. Add items from the menu."
- Use the same word for the same action everywhere: Add, Place order, Add to menu, Delete.
- Format money from one currency setting. Do not assume a currency; ask the user or use a single configurable constant.

## Quality floor

- Responsive from 360px wide. Declare `viewport-fit=cover` and respect safe-area insets.
- Visible keyboard focus on every control (3px outline).
- Every input has a label. Icon-only buttons have `aria-label`.
- Contrast at least 4.5:1 for text. Check `--on-primary` on `--primary`.
- Respect `prefers-reduced-motion`. Use motion only to confirm an action, such as the order confirmation.
- Escape all user-entered text before rendering it.

## Before finishing

Confirm each point:
1. Customer page background is `#fff1e8`, primary is `#8fd9b6`, admin pages are white.
2. Placing an order from the landing page shows it in the admin Orders list.
3. Hiding an item removes it from the customer menu.
4. The three order fields are validated.
5. Layout works at 360px and at 1280px wide.
