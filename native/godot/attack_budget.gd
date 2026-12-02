extends RefCounted
## adventure-party.js repositoryAttacksThisRound / fighter*AttacksThisRound.
static func melee(combat:Dictionary,round_number:int) -> int:
 var policy:Dictionary=combat.get("attackBudget",{})
 if policy.get("kind","repository")=="fighter":
  var level=int(policy.get("level",1));var specialized=bool(policy.get("specialized",false))
  if specialized:
   if level>=13:return 3 if round_number%2==0 else 2
   if level>=7:return 2
   return 2 if round_number%2==0 else 1
  if level>=13:return 2
  if level>=7:return 2 if round_number%2==0 else 1
  return 1
 var rate=float(policy.get("rate",1.0))
 if not is_finite(rate) or rate<=0:rate=1.0
 return floori(rate)+(1 if fposmod(rate,1.0)>0 and round_number%2==0 else 0)
