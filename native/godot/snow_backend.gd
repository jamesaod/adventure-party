extends RefCounted
# The accepted uniform-baseline system is the ordinary executable default.
# Historical backends require explicit comparison switches.
static func baseline_enabled()->bool:
 var args:=OS.get_cmdline_user_args()
 if args.has("--snow-baseline-trial"):return true
 return not (args.has("--snow-gpu-authority-trial") or args.has("--snow-legacy-comparison") or args.has("--snow-node-comparison"))
