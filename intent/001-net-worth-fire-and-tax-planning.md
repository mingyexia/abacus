# Intent: Abacus, my local personal finance app

**Author** — Project owner, with Codex

## Problem

I use spreadsheets to track my accounts, monthly spending, progress toward financial independence and early retirement (FIRE), and estimated taxes. I want a clearer visual picture of how I’m doing. I’m happy to enter balances myself, but keeping tax brackets and formulas up to date by hand is tedious.

## Proposed outcome

When I open Abacus, I want to see what I’m worth and how close I am to my FIRE target. I’ll check withholding and projected tax balances in a separate tax planning view.

### Main dashboard

- **Top** — Show current net worth, FIRE target, and FIRE progress percentage. Keep projected tax balances off the dashboard.
- **Middle** — Plot net worth and the changing FIRE target together on a historical line chart.
- **Bottom** — Show FIRE progress over time and a breakdown of current wealth by account type.

### Net worth and FIRE

- Import dated totals for net worth, FIRE target, and FIRE progress percentage from my spreadsheets. Plot these values as recorded. My historical data has no individual account balances.
- Let me choose one date, enter total balances for all my checking, savings, 401(k), taxable brokerage, and employer brokerage accounts on one screen, and save them together as a net worth snapshot. I usually do this once a year, but I want to take snapshots whenever I choose. Keep every snapshot for the trend charts.
- Let me update one account independently by entering its balance and the date. Automatically recalculate net worth using each account’s latest known balance as of that date. Keep each account’s balance history and show when its balance was last updated.
- Import historical monthly spending totals from my spreadsheets. Going forward, I’ll enter one actual spending total after each month ends.
- Calculate my current FIRE target as 25 times total spending for the 12 most recent completed months with recorded totals. Use both imported and manually entered totals. Exclude the current month. Skip missing months and reach back as far as needed to include 12 recorded months.
- Chart my FIRE progress over time as a percentage of the target reached, using my entire net worth.

I want to see whether I’m getting closer to financial independence even when my spending changes and the target moves.

### 2026 tax planning

Help me spot underwithholding early enough to act. Estimate US federal and California income taxes separately for a single filer.

- Start with year-to-date income and withholding. Project remaining salary from the expected amount per paycheck and number of paychecks left. Do the same for RSU income using the expected dollar value per vest and number of vests left.
- Let me enter expected federal and California withholding amounts per paycheck and per vest. Include bonuses, dividends, interest, and realized capital gains and losses in the full-year income projection.
- Support state and local taxes (SALT) as the only itemized deduction category in the first version. Compare itemized deductions with the standard deduction separately under federal and California rules.
- Let me enter prior-year adjusted gross income (AGI) and tax liability for each of my federal and California returns to help assess underpayment penalty risk.
- For each jurisdiction, show projected tax, withholding, and the expected balance due or refund. Flag a projected balance due and potential underpayment penalty risk separately. Make clear when information is missing to assess that risk.

## Affected users and systems

I’m the only user. Abacus will bring the work I currently do in spreadsheets together on one computer. I’ll supply the financial figures myself.

## Constraints

- The app must work entirely offline. Keep the live database and calculations on my Mac. Abacus must never connect to financial institutions or cloud services or download tax rules at runtime.
- Let me back up and restore unencrypted database snapshots through app menus and Terminal commands. I can choose a local Dropbox folder for backups and let Dropbox sync those copies separately.
- Bundle the 2026 tax rules with the app. I’ll request codebase updates when rules change so I don’t have to maintain brackets or formulas myself.
- Count only withholding toward tax payments in the first version. Exclude separate estimated tax payments from balance projections and penalty risk assessments.
- The first version tracks account totals and monthly spending totals. Individual holdings, transaction tracking, and other financial planning tools are outside its scope.
- Include all accounts in FIRE progress for now. Later, I may want additional views that exclude selected accounts.

## Open questions

- No outstanding questions for the first-version scope.
