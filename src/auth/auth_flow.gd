## Which account screen comes next. Plain logic with no nodes, so it can be
## unit tested.
##
## First launch:   AGE -> WELCOME -> (EMAIL) -> PROFILE -> CELEBRATE -> game
## Returning:      WELCOME_BACK -> game (the sign-in screens never show)
## Profile unsaved: PROFILE (the app was closed half way through)
class_name AuthFlow
extends RefCounted

enum Step { AGE, WELCOME, EMAIL, PROFILE, CELEBRATE, WELCOME_BACK, ACCOUNT }


## The first screen on launch.
static func first_step(has_birth_year: bool, signed_in: bool, has_profile: bool) -> Step:
	if signed_in:
		return Step.WELCOME_BACK if has_profile else Step.PROFILE
	if not has_birth_year:
		return Step.AGE
	return Step.WELCOME


## After any successful sign-in: new accounts make a profile, returning
## ones go straight in.
static func after_sign_in(has_profile: bool) -> Step:
	return Step.WELCOME_BACK if has_profile else Step.PROFILE


## Where the back button leads from [param step]. [constant Step.AGE] and
## [constant Step.WELCOME] have nowhere to go back to; they return
## themselves and the screen leaves the app instead.
static func back_from(step: Step) -> Step:
	match step:
		Step.EMAIL, Step.PROFILE:
			return Step.WELCOME
	return step
