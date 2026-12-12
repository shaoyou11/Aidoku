//
//  View.swift
//  Aidoku
//
//  Created by Skitty on 7/21/22.
//

import SwiftUI

struct NoHitTesting: ViewModifier {
    func body(content: Content) -> some View {
        SwiftUIWrapper { content }.allowsHitTesting(false)
    }
}

struct SwiftUIWrapper<T: View>: UIViewControllerRepresentable {
    let content: () -> T
    func makeUIViewController(context: Context) -> UIHostingController<T> {
        UIHostingController(rootView: content())
    }
    func updateUIViewController(_ uiViewController: UIHostingController<T>, context: Context) {}
}

extension View {
    @ContentBuilder
    func userInteractionDisabled(_ disabled: Bool = true) -> some View {
        if disabled {
            self.modifier(NoHitTesting())
        } else {
            self
        }
    }

//    @ContentBuilder
//    func hidden(_ hidden: Bool) -> some View {
//        if hidden {
//            self.hidden()
//        } else {
//            self
//        }
//    }
}

extension View {
    @ContentBuilder
    func offsetListSeparator() -> some View {
        if #available(iOS 16.0, *) {
            self.alignmentGuide(.listRowSeparatorLeading) { d in
                d[.leading]
            }
        } else {
            self
        }
    }
}

extension View {
    func scrollClipDisabledPlease() -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            return self.scrollClipDisabled()
        } else {
            return self
        }
    }

    func scrollTargetLayoutPlease(isEnabled: Bool = true) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            return self.scrollTargetLayout(isEnabled: isEnabled)
        } else {
            return self
        }
    }

    func scrollViewAlignedPlease() -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            return self.scrollTargetBehavior(.viewAligned)
        } else {
            return self
        }
    }

//    func scrollPagingPlease() -> some View {
//        if #available(iOS 17.0, macOS 14.0, *) {
//            return self.scrollTargetBehavior(.paging)
//        } else {
//            return self
//        }
//    }

    func scrollBackgroundHiddenPlease() -> some View {
        if #available(iOS 16.0, macOS 13.0, *) {
            return self.scrollContentBackground(.hidden)
        } else {
            return self.introspect(.scrollView, on: .iOS(.v15)) { scrollView in
                scrollView.backgroundColor = .clear
            }
        }
    }

    func scrollPositionPlease(id: Binding<(some Hashable)?>, anchor: UnitPoint? = nil) -> some View {
        if #available(iOS 17.0, *) {
            return self.scrollPosition(id: id, anchor: anchor)
        } else {
            return self
        }
    }

    func contentTransitionDisabledPlease() -> some View {
        if #available(iOS 16.0, macOS 13.0, *) {
            return self.contentTransition(.identity)
        } else {
            return self
        }
    }

    func listSectionSpacingPlease(_ spacing: CGFloat) -> some View {
        if #available(iOS 17.0, *) {
            return self.listSectionSpacing(spacing)
        } else {
            return self
        }
    }

    func scrollDismissesKeyboardInteractively() -> some View {
        if #available(iOS 16.0, *) {
            return self.scrollDismissesKeyboard(.interactively)
        } else {
            return self
        }
    }

    func scrollDismissesKeyboardImmediately() -> some View {
        if #available(iOS 16.0, *) {
            return self.scrollDismissesKeyboard(.immediately)
        } else {
            return self
        }
    }

    func contentMarginsPlease(
        _ edges: Edge.Set = .all,
        _ length: CGFloat?,
    ) -> some View {
        if #available(iOS 17.0, *) {
            return self.contentMargins(edges, length)
        } else {
            return self
        }

    }

    func matchedTransitionSourcePlease(id: some Hashable, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            return self.matchedTransitionSource(id: id, in: namespace)
        } else {
            return self
        }
    }

    func navigationTransitionZoom(sourceID: some Hashable, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            return self.navigationTransition(.zoom(sourceID: sourceID, in: namespace))
        } else {
            return self
        }
    }

    func menuActionDismissDisabled() -> some View {
        if #available(iOS 16.4, *) {
            return self.menuActionDismissBehavior(.disabled)
        } else {
            return self
        }
    }

    func centerScrollAnchorPlease() -> some View {
        if #available(iOS 18.0, *) {
            return self.defaultScrollAnchor(.center, for: .alignment)
        } else {
            return self
        }
    }

    func onChangeWrapper<V: Equatable>(
        of value: V,
        initial: Bool = false,
        _ action: @escaping (_ oldValue: V, _ newValue: V) -> Void
    ) -> some View {
        if #available(iOS 17.0, *) {
            return self.onChange(of: value, initial: initial, action)
        } else {
            return self.onChange(of: value) { newValue in
                action(newValue, newValue)
            }
        }
    }
}

extension View {
    @ContentBuilder
    func tag<T: Hashable>(_ tag: T, selectable: Bool) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            self
                .tag(tag)
                .selectionDisabled(!selectable)
        } else {
            if selectable {
                self.tag(tag)
            } else {
                // not setting a tag makes items not selectable ios <17
                self
            }
        }
    }
}

enum AnimationOptions {
    case linear
    case easeIn
    case easeOut
    case easeInOut
}

extension View {
    static func animate(
        duration: CGFloat,
        options: AnimationOptions = .linear,
        _ execute: @escaping () -> Void
    ) async {
        await withCheckedContinuation { continuation in
            let animation: Animation = switch options {
                case .linear:
                    .linear(duration: duration)
                case .easeIn:
                    .easeIn(duration: duration)
                case .easeOut:
                    .easeOut(duration: duration)
                case .easeInOut:
                    .easeInOut(duration: duration)
            }
            // todo: this has some bugs
//            if #available(iOS 17.0, *) {
//                withAnimation(animation) {
//                    execute()
//                } completion: {
//                    continuation.resume()
//                }
//            } else {
                withAnimation(animation) {
                    execute()
                }

                DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
                    continuation.resume()
                }
//            }
        }
    }

    func animate(
        duration: CGFloat,
        options: AnimationOptions = .linear,
        _ execute: @escaping () -> Void
    ) async {
        await Self.animate(duration: duration, options: options, execute)
    }
}

extension View {
    /// Focuses next field in sequence, from the given `FocusState`.
    /// Requires a currently active focus state and a next field available in the sequence.
    ///
    /// Example usage:
    /// ```
    /// .onSubmit { self.focusNextField($focusedField) }
    /// ```
    /// Given that `focusField` is an enum that represents the focusable fields. For example:
    /// ```
    /// @FocusState private var focusedField: Field?
    /// enum Field: Int, Hashable {
    ///    case name
    ///    case country
    ///    case city
    /// }
    /// ```
    func focusNextField<F: RawRepresentable>(_ field: FocusState<F?>.Binding) where F.RawValue == Int {
        guard let currentValue = field.wrappedValue else { return }
        let nextValue = currentValue.rawValue + 1
        if let newValue = F(rawValue: nextValue) {
            field.wrappedValue = newValue
        }
    }
}

extension View {
    /// Applies the given transform if the given condition evaluates to `true`.
    /// - Parameters:
    ///   - condition: The condition to evaluate.
    ///   - transform: The transform to apply to the source `View`.
    /// - Returns: Either the original `View` or the modified `View` if the condition is `true`.
    @ContentBuilder func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
}

extension View {
    @ContentBuilder func modifier<Content: View>(@ContentBuilder _ transform: (Self) -> Content) -> some View {
        transform(self)
    }
}

extension View {
    @ContentBuilder
    func confirmationDialogOrAlert<S, A, M>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ContentBuilder actions: () -> A,
        @ContentBuilder message: () -> M
    ) -> some View where S: StringProtocol, A: View, M: View {
        if #available(iOS 26.0, *) {
            self.alert(
                title,
                isPresented: isPresented,
                actions: actions,
                message: message
            )
        } else {
            self.confirmationDialog(
                title,
                isPresented: isPresented,
                titleVisibility: titleVisibility,
                actions: actions,
                message: message
            )
        }
    }
}

// Shared root-page chrome; setting and reader subpages retain their own presentation.
enum ShelfPageBackground {
    static let color = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 9 / 255, green: 10 / 255, blue: 13 / 255, alpha: 1)
            : UIColor(red: 248 / 255, green: 250 / 255, blue: 254 / 255, alpha: 1)
    }
}

enum ShelfTitleStyle {
    static let size: CGFloat = 19
    static var uiFont: UIFont {
        UIFontMetrics(forTextStyle: .headline).scaledFont(for: .systemFont(ofSize: size, weight: .semibold))
    }
}

struct ShelfTitleMenu<Content: View>: View {
    @ScaledMetric(relativeTo: .headline) private var titleSize = ShelfTitleStyle.size
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        Menu(content: content) {
            HStack(spacing: 7) {
                Text(title).font(.system(size: titleSize, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.85)
                Image(systemName: "chevron.down.circle.fill")
                    .symbolRenderingMode(.hierarchical)
                    .font(.system(size: 17))
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(.primary)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

extension View {
    @ViewBuilder
    func shelfRootChrome() -> some View {
        if #available(iOS 16.0, *) {
            self.background(Color(uiColor: ShelfPageBackground.color))
                .toolbarBackground(.hidden, for: .navigationBar)
        } else {
            self.background(Color(uiColor: ShelfPageBackground.color))
        }
    }
}
