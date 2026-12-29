# Independent arithmetic for the synthetic examples. Never import into the app.
def net_worth:
  .as_of as $day
  | [.balances[] | select(.date <= $day)]
  | group_by(.account)
  | map(max_by(.date).cents)
  | {net_worth_cents: add};

def fire:
  .as_of[:7] as $month
  | (.spending_cents | to_entries | map(select(.key < $month))
     | sort_by(.key) | .[-12:] | map(.value)) as $totals
  | if ($totals | length) != 12 then error("need 12 completed months") else . end
  | ($totals | add * 25) as $target
  | {target_cents: $target, progress_percent: (.net_worth_cents * 100 / $target)};

def withholding:
  (.withheld_ytd_cents + .paychecks_left * .per_paycheck_cents
   + .vests_left * .per_vest_cents) as $paid
  | (.projected_tax_cents - $paid) as $balance
  | {withheld_cents: $paid, due_cents: ([$balance, 0] | max),
     refund_cents: ([-$balance, 0] | max)};

def reference:
  if .calculation == "net_worth" then .input | net_worth
  elif .calculation == "fire" then .input | fire
  elif .calculation == "withholding" then .input | withholding
  else error("unknown calculation \(.calculation)") end;

# Slurp so an empty file cannot silently pass.
if length != 1 or (.[0] | type != "array" or length == 0)
then error("expected one nonempty array of examples") else . end
| .[0]
| if any(.[]; .id | type != "string" or length == 0)
     or (unique_by(.id) | length) != length
  then error("each example needs a unique, nonempty id") else . end
| .[]
| .id as $id
| (try reference catch error("\($id): \(.)")) as $result
| if .expected == $result then "ok - \($id)"
  else error("\($id): expected \(.expected), calculated \($result)") end
