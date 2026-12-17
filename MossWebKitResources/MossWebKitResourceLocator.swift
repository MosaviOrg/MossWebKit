import Foundation

@objc(MossWebKitResourceLocator)
public final class MossWebKitResourceLocator: NSObject {
    @objc public static var bundle: Bundle {
        .module
    }
}
