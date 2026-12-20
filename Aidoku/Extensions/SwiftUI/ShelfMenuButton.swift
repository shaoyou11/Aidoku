import SwiftUI

// Keep the existing UIActions (including deferred, multi-select filters) as
// the single source of truth. Resolve them only once for each presentation.
final class ShelfMenuButton: UIButton, UIPopoverPresentationControllerDelegate {
    var provider: () -> UIMenu? = { nil }

    init(title: String, provider: @escaping () -> UIMenu?) {
        super.init(frame: .zero)
        self.provider = provider
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: "chevron.down.circle.fill",
                               withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .medium))
        config.imagePlacement = .trailing
        config.imagePadding = 7
        config.imageColorTransformer = UIConfigurationColorTransformer { _ in .secondaryLabel }
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var result = attrs
            result.font = ShelfTitleStyle.uiFont
            return result
        }
        config.titleLineBreakMode = .byTruncatingTail
        config.baseForegroundColor = .label
        config.title = title
        configuration = config
        addTarget(self, action: #selector(openMenu), for: .touchUpInside)
        sizeToFit()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: min(260, size.width), height: max(size.height, 44))
    }

    @objc private func openMenu() {
        var responder: UIResponder? = self
        while let current = responder, !(current is UIViewController) { responder = current.next }
        guard let host = responder as? UIViewController, host.presentedViewController == nil,
              let menu = provider(), !menu.children.isEmpty else { return }
        let panel = UIViewController()
        panel.modalPresentationStyle = .popover
        let popover = panel.popoverPresentationController
        popover?.sourceView = self
        popover?.sourceRect = bounds
        popover?.permittedArrowDirections = .up
        popover?.delegate = self
        let scroll = UIScrollView()
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 2
        let font = UIFont.preferredFont(forTextStyle: .callout)
        let rowHeight = max(44, ceil(font.lineHeight + 16))
        let width = min(292, UIFontMetrics.default.scaledValue(for: 222))

        func append(_ element: UIMenuElement) {
            let attributes = (element as? UIAction)?.attributes ?? []
            guard !attributes.contains(.hidden) else { return }
            if let section = element as? UIMenu, section.options.contains(.displayInline) {
                if !section.title.isEmpty {
                    let heading = UILabel()
                    heading.font = .preferredFont(forTextStyle: .caption1)
                    heading.textColor = .secondaryLabel
                    heading.text = "  " + section.title
                    stack.addArrangedSubview(heading)
                }
                section.children.forEach { append($0) }
                return
            }
            let row = UIButton(type: .system)
            let selected = (element as? UIAction)?.state == .on
            let disabled = attributes.contains(.disabled)
            let ink: UIColor = attributes.contains(.destructive) ? .systemRed : tintColor
            let icon = UIImageView(image: element.image ?? UIImage(systemName: element is UIAction ? "books.vertical" : "line.3.horizontal.decrease"))
            icon.contentMode = .scaleAspectFit
            icon.tintColor = ink
            let text = UILabel()
            text.font = font
            text.adjustsFontSizeToFitWidth = true
            text.minimumScaleFactor = 0.8
            text.text = element.title.isEmpty ? NSLocalizedString("BUTTON_FILTER") : element.title
            text.textColor = attributes.contains(.destructive) ? .systemRed : .label
            let mark = UIImageView(image: UIImage(systemName: selected ? "checkmark" : "chevron.right"))
            mark.contentMode = .scaleAspectFit
            mark.tintColor = selected ? ink : .tertiaryLabel
            mark.alpha = selected || !(element is UIAction) ? 1 : 0
            let line = UIStackView(arrangedSubviews: [icon, text, mark])
            line.isUserInteractionEnabled = false
            line.spacing = 6
            line.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(line)
            NSLayoutConstraint.activate([
                line.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 8),
                line.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -8),
                line.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                icon.widthAnchor.constraint(equalToConstant: 22),
                mark.widthAnchor.constraint(equalToConstant: 15),
                row.heightAnchor.constraint(equalToConstant: rowHeight)
            ])
            row.layer.cornerRadius = 14
            row.layer.cornerCurve = .continuous
            row.accessibilityLabel = text.text
            if selected { row.accessibilityTraits.insert(.selected) }
            row.isEnabled = !disabled
            row.alpha = disabled ? 0.42 : 1
            row.configuration = .plain()
            row.configurationUpdateHandler = { button in
                button.backgroundColor = ink.withAlphaComponent(button.isHighlighted ? 0.19 : selected ? 0.11 : 0)
            }
            if let action = element as? UIAction {
                row.addAction(UIAction { [weak panel, weak self] _ in
                    panel?.dismiss(animated: true) { self?.sendAction(action) }
                }, for: .touchUpInside)
            } else {
                row.menu = (element as? UIMenu) ?? UIMenu(children: [element])
                row.showsMenuAsPrimaryAction = true
            }
            stack.addArrangedSubview(row)
        }
        menu.children.forEach { append($0) }
        scroll.translatesAutoresizingMaskIntoConstraints = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        panel.view.addSubview(scroll)
        scroll.addSubview(stack)
        let safe = panel.view.safeAreaLayoutGuide
        let content = scroll.contentLayoutGuide
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: safe.leadingAnchor), scroll.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: safe.topAnchor), scroll.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -8),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -8),
            stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -16)
        ])
        let height = stack.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).height
        panel.preferredContentSize = CGSize(width: width, height: min(500, height + 16))
        UISelectionFeedbackGenerator().selectionChanged()
        host.present(panel, animated: true)
    }

    func adaptivePresentationStyle(for controller: UIPresentationController) -> UIModalPresentationStyle { .none }
    func adaptivePresentationStyle(for controller: UIPresentationController, traitCollection: UITraitCollection) -> UIModalPresentationStyle { .none }
}

struct ShelfTitleMenu: UIViewRepresentable {
    let title: String
    let provider: () -> UIMenu
    func makeUIView(context: Context) -> ShelfMenuButton { ShelfMenuButton(title: title, provider: provider) }
    func updateUIView(_ view: ShelfMenuButton, context: Context) {
        view.configuration?.title = title
        view.provider = provider
    }
}
