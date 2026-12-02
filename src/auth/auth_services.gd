## Picks the account backend from auth_config.tres: [SupabaseAuthService]
## (real Google: the account sheet on Android, the browser elsewhere), or
## [MockAuthService] only when [member AuthConfig.use_mock] is on.
##
## Example:
##   var svc := AuthServices.make(config, store, get_tree())
class_name AuthServices
extends RefCounted


static func make(config: AuthConfig, store: AccountStore, tree: SceneTree) -> AuthService:
	if config.use_mock:
		return MockAuthService.new(config, store, tree)
	return SupabaseAuthService.new(config, store, tree)


## True when [param store] holds a session the chosen backend can use. A
## mock session left over from a test build does not count for the real one.
static func has_session(service: AuthService, store: AccountStore) -> bool:
	return _usable(store, service.is_mock())


## [method has_session] without a service at hand (Settings, built before
## it is in the tree).
static func store_has_session(config: AuthConfig, store: AccountStore) -> bool:
	return _usable(store, config.use_mock)


static func _usable(store: AccountStore, mock: bool) -> bool:
	if not store.signed_in() or store.provider == "guest":
		return false
	return mock or not store.refresh_token.is_empty()
