--!strict

export type Unsubscribe = () -> ()

export type Atom<T> = {
	value: T,
	version: number,
	dirty: boolean,
	_subscribers: { ((T) -> ()) },
	_signal: any,
}

export type Store<K, V> = {
	_data: { [K]: V },
	version: number,
	_dirtyKeys: { [K]: boolean },
	_subscribers: { ((K?, V?) -> ()) },
	_signal: any,
}

export type Computed<T> = {
	_fn: () -> T,
	_cache: T?,
	dirty: boolean,
	_deps: { [any]: boolean },
	_sources: { any },
	_subscribers: { (() -> ()) },
	_signal: any,
	_unsubscribes: { (() -> ()) }?,
}

export type Snapshot<K, V> = { [K]: V }

return {}