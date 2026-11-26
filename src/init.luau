--!strict

local sapphire = require(script.core)

export type Unsubscribe = sapphire.Unsubscribe
export type Atom<T> = sapphire.Atom<T>
export type Store<K, V> = sapphire.Store<K, V>
export type Computed<T> = sapphire.Computed<T>
export type ComputedHandle<T> = sapphire.ComputedHandle<T>
export type Snapshot<K, V> = sapphire.Snapshot<K, V>

return table.freeze(sapphire)