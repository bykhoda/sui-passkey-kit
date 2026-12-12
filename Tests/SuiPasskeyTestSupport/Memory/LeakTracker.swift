/// Collects weak references and reports objects that outlive their owner's scope.
public final class LeakTracker {
    private var references: [WeakReference] = []

    public init() {}

    public func track(_ object: AnyObject) {
        references.append(WeakReference(object))
    }

    public var leakedTypeNames: [String] {
        references.filter { $0.object != nil }.map(\.typeName)
    }
}
