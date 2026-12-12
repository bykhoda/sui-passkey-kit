struct WeakReference {
    weak var object: AnyObject?
    let typeName: String

    init(_ object: AnyObject) {
        self.object = object
        typeName = String(describing: type(of: object))
    }
}
