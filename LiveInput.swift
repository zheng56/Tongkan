import Foundation

@MainActor
protocol LiveInput: AnyObject {
    var onFrame: ((Data,String,Date) -> Void)? { get set }
    var onState: ((Bool,String) -> Void)? { get set }
    func select()
    func stop(_ note: String)
}

extension Video: LiveInput {}
