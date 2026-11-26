--!strict

export type Unsubscribe = () -> ()

export type Atom<T> = {
	value: T,
	version: number,
	_signal: any,
	_listeners: any,
	_notify: () -> (),
}

export type Store<K, V> = {
	_data: { [K]: V },
	version: number,
	_dirtyKeys: { [K]: boolean },
	_dirtyOrder: { K },
	_signal: any,
	_listeners: any,
	_notify: () -> (),
}

export type Computed<T> = {
	_fn: () -> T,
	_cache: T?,
	dirty: boolean,
	destroyed: boolean,
	_deps: { [any]: boolean },
	_unsubscribes: { () -> () },
	_signal: any,
	_listeners: any,
	_watcher: (() -> ())?,
	_last: T?,
	_notify: (() -> ())?,
}

export type Snapshot<K, V> = { [K]: V }

return {}
