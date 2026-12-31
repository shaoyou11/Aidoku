//
//  DownloadedMangaView.swift
//  Aidoku
//
//  Created by doomsboygaming on 6/25/25.
//

import AidokuRunner
import SwiftUI

struct DownloadedMangaView: View {
    @ObservedObject private var privacy = PrivacyDisplayStore.shared
    @StateObject private var viewModel: ViewModel
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var path: NavigationCoordinator

    private struct UploadSelection: Identifiable {
        let id = UUID()
        let chapters: [DownloadedChapterInfo]
    }
    @State private var nasUpload: UploadSelection?
    @State private var openChapter: DownloadedChapterInfo?
    @State private var editMode = EditMode.inactive
    @State private var selectedChapters: Set<ChapterIdentifier> = []
    @State private var showingRemoveConfirmation = false

    @Namespace private var transitionNamespace

    init(manga: DownloadedMangaInfo) {
        self._viewModel = StateObject(wrappedValue: .init(manga: manga))
    }

    private var contentHidden: Bool {
        !privacy.policy.allows(viewModel.manga.mangaIdentifier)
    }

    var body: some View {
        let content = Group {
            if contentHidden {
                UnavailableView(
                    "内容已隐藏", systemImage: "eye.slash",
                    description: Text("返回书架，连续三击底部书架可临时显示。")
                )
            } else if viewModel.chapters.isEmpty {
                if viewModel.isLoading {
                    ProgressView(NSLocalizedString("LOADING_ELLIPSIS"))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    emptyStateView
                }
            } else {
                chaptersList
            }
        }
        .navigationTitle(contentHidden ? "下载详情" : viewModel.manga.displayTitle)
        .onChange(of: contentHidden) { hidden in
            if hidden {
                nasUpload = nil
                openChapter = nil
                selectedChapters = []
                showingRemoveConfirmation = false
                viewModel.showingDeleteAllConfirmation = false
                editMode = .inactive
            }
        }
        .sheet(item: $nasUpload, onDismiss: { Task { await viewModel.loadChapters() } }) { selection in
            if !contentHidden {
                NASComicUploadView(manga: viewModel.manga, chapters: selection.chapters)
            }
        }
        .navigationBarBackButtonHidden(editMode == .active)
        .onChange(of: editMode) { mode in
            if mode == .inactive {
                selectedChapters = []
            }
            updateEditingChrome(isEditing: mode == .active, animated: true)
        }
        .onDisappear {
            guard editMode == .active else { return }
            editMode = .inactive
            selectedChapters = []
            updateEditingChrome(isEditing: false, animated: false)
        }
        .onChange(of: viewModel.chapters) { chapters in
            let validIds = Set(chapters.map { chapterIdentifier(for: $0) })
            selectedChapters = selectedChapters.intersection(validIds)
            if selectedChapters.isEmpty {
                showingRemoveConfirmation = false
            }
            if chapters.isEmpty && editMode == .active {
                withAnimation {
                    editMode = .inactive
                }
            }
        }
        .task {
            await viewModel.loadChapters()
            await viewModel.loadHistory()
        }
        .alert(NSLocalizedString("REMOVE_ALL_DOWNLOADS"), isPresented: $viewModel.showingDeleteAllConfirmation) {
            Button(NSLocalizedString("CANCEL"), role: .cancel) { }
            Button(NSLocalizedString("REMOVE"), role: .destructive) {
                guard !contentHidden else { return }
                viewModel.deleteAllChapters()
            }
        } message: {
            Text(NSLocalizedString("REMOVE_ALL_DOWNLOADS_CONFIRM"))
        }
        .alert(NSLocalizedString("REMOVE_DOWNLOADS"), isPresented: $showingRemoveConfirmation) {
            Button(NSLocalizedString("CANCEL"), role: .cancel) {}
            Button(NSLocalizedString("REMOVE"), role: .destructive) {
                guard !contentHidden else { return }
                viewModel.delete(chapters: selectedChapters)
                withAnimation {
                    editMode = .inactive
                }
            }
        } message: {
            Text(NSLocalizedString("REMOVE_DOWNLOADS_CONFIRM"))
        }
        .fullScreenCover(item: $openChapter) { chapter in
            SwiftUIReaderNavigationController(
                source: SourceManager.shared.store.source(for: viewModel.manga.sourceId),
                manga: viewModel.manga.toManga(),
                chapter: chapter.toChapter()
            )
            .ignoresSafeArea()
            .navigationTransitionZoom(sourceID: chapter, in: transitionNamespace)
        }

        if #available(iOS 26.0, *) {
            content
                .toolbar {
                    toolbarContentiOS26
                }
        } else {
            content
                .toolbar {
                    toolbarContentBase

                    ToolbarItemGroup(placement: .bottomBar) {
                        if editMode == .active {
                            HStack {
                                Spacer()
                                removeSelectedButton
                            }
                        }
                    }
                }
        }
    }

    @ContentBuilder
    private var toolbarContentBase: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            if editMode == .active && !contentHidden {
                let allSelected = !viewModel.chapters.isEmpty
                    && viewModel.chapters.allSatisfy { selectedChapters.contains(chapterIdentifier(for: $0)) }
                Button {
                    if allSelected {
                        selectedChapters = []
                    } else {
                        selectedChapters = Set(viewModel.chapters.map { chapterIdentifier(for: $0) })
                    }
                } label: {
                    if allSelected {
                        Text(NSLocalizedString("DESELECT_ALL"))
                    } else {
                        Text(NSLocalizedString("SELECT_ALL"))
                    }
                }
                .disabled(viewModel.chapters.isEmpty)
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            if editMode == .active && !contentHidden {
                DoneButton {
                    withAnimation {
                        editMode = .inactive
                    }
                }
            } else if !contentHidden {
                Menu {
                    Section {
                        if viewModel.manga.isInLibrary, let source = SourceManager.shared.store.source(for: viewModel.manga.sourceId) {
                            Button {
                                openMangaView(source: source)
                            } label: {
                                Label(NSLocalizedString("VIEW_SERIES"), systemImage: "book")
                            }
                        }

                        Button {
                            if let url = DownloadManager.shared.getMangaDirectoryUrl(identifier: viewModel.manga.mangaIdentifier) {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            Label(NSLocalizedString("VIEW_FILES"), systemImage: "folder")
                        }
                    }

                    if viewModel.chapters.contains(where: { !$0.failed }) {
                        Button {
                            nasUpload = UploadSelection(chapters: viewModel.chapters.filter { !$0.failed })
                        } label: { Label("上传已下载章节到 NAS", systemImage: "externaldrive.badge.plus") }
                    }
                    if !viewModel.chapters.isEmpty {
                        Section {
                            Button {
                                withAnimation {
                                    editMode = .active
                                }
                            } label: {
                                Label(NSLocalizedString("SELECT"), systemImage: "checkmark.circle")
                            }
                            Button(role: .destructive, action: viewModel.confirmDeleteAll) {
                                Label(NSLocalizedString("REMOVE_ALL_DOWNLOADS"), systemImage: "trash")
                            }
                        }
                    }
                } label: {
                    MoreIcon()
                }
                .disabled(contentHidden)
            }
        }
    }

    @available(iOS 26.0, *)
    @ContentBuilder
    private var toolbarContentiOS26: some ToolbarContent {
        toolbarContentBase

        if editMode == .active {
            ToolbarSpacer(.flexible, placement: .bottomBar)

            ToolbarItem(placement: .bottomBar) {
                removeSelectedButton
            }
        }
    }

    private var removeSelectedButton: some View {
        Button(NSLocalizedString("REMOVE")) {
            showingRemoveConfirmation = true
        }
        .disabled(contentHidden || selectedChapters.isEmpty)
    }

    private func updateEditingChrome(isEditing: Bool, animated: Bool) {
        guard let navigationController = path.navigationController else { return }
        navigationController.setDismissGesturesEnabled(!isEditing)
        func apply() {
            if isEditing {
                navigationController.isToolbarHidden = false
            }
            navigationController.toolbar.alpha = isEditing ? 1 : 0
            if #available(iOS 26.0, *) {
                navigationController.tabBarController?.isTabBarHidden = isEditing
            }
        }
        if animated {
            UIView.animate(withDuration: 0.3, animations: apply) { _ in
                if !isEditing && editMode == .inactive {
                    navigationController.isToolbarHidden = true
                }
            }
        } else {
            apply()
            if !isEditing {
                navigationController.isToolbarHidden = true
            }
        }
    }

    private func chapterIdentifier(for chapter: DownloadedChapterInfo) -> ChapterIdentifier {
        ChapterIdentifier(
            sourceKey: viewModel.manga.sourceId,
            mangaKey: viewModel.manga.mangaId,
            chapterKey: chapter.chapterId
        )
    }

    private var emptyStateView: some View {
        UnavailableView(
            NSLocalizedString("NO_DOWNLOADS"),
            systemImage: "arrow.down.circle",
            description: Text(NSLocalizedString("NO_DOWNLOADS_TEXT"))
        )
        .ignoresSafeArea()
    }

    private var chaptersList: some View {
        List(selection: $selectedChapters) {
            Section {
                mangaInfoHeader
            }

            Section {
                ForEach(viewModel.chapters) { chapter in
                    let identifier = chapterIdentifier(for: chapter)
                    if editMode == .inactive {
                        Button {
                            guard !contentHidden else { return }
                            openChapter = chapter
                        } label: {
                            ChapterRow(chapter: chapter, history: viewModel.readingHistory[chapter.chapterId])
                        }
                        .foregroundStyle(.primary)
                        .disabled(chapter.failed)
                        .swipeActions {
                            Button(role: .destructive) {
                                guard !contentHidden else { return }
                                viewModel.deleteChapter(chapter)
                            } label: {
                                Label(NSLocalizedString("DELETE"), systemImage: "trash")
                            }
                        }
                        .contextMenu {
                            if !chapter.failed {
                                Button {
                                    showShareSheet(chapter: chapter)
                                } label: {
                                    Label(NSLocalizedString("SHARE"), systemImage: "square.and.arrow.up")
                                }
                                Button {
                                    guard !contentHidden else { return }
                                    nasUpload = UploadSelection(chapters: [chapter])
                                } label: { Label("上传本章到 NAS", systemImage: "externaldrive.badge.plus") }
                            }
                        }
                        .matchedTransitionSourcePlease(id: chapter, in: transitionNamespace)
                        .tag(identifier)
                    } else {
                        ChapterRow(chapter: chapter, history: viewModel.readingHistory[chapter.chapterId])
                            .tag(identifier)
                    }
                }
            } header: {
                HStack {
                    Text(NSLocalizedString("DOWNLOADED_CHAPTERS"))

                    Spacer()

                    if editMode == .inactive {
                        Button(action: viewModel.toggleSortOrder) {
                            Image(systemName: viewModel.sortAscending ? "arrow.up" : "arrow.down")
                                .imageScale(.small)
                        }
                    }
                }
            }
        }
        .environment(\.editMode, $editMode)
        .clearsStaleListSelection(selectedChapters)
        .restoresListSelectionOnAppear($selectedChapters)
    }

    private var mangaInfoHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
        HStack(spacing: 12) {
            MangaCoverView(
                source: SourceManager.shared.store.source(for: viewModel.manga.sourceId),
                coverImage: viewModel.details?.cover ?? viewModel.manga.coverUrl ?? "",
                width: 56,
                height: 56 * 3/2
            )

            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.manga.displayTitle)
                    .font(.callout)
                    .lineLimit(2)

                // Format like chapter subtitles: Date • Size
                Text(formatMangaSubtitle())
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if viewModel.manga.isInLibrary {
                    HStack(spacing: 4) {
                        Image(systemName: "books.vertical.fill")
                            .imageScale(.small)
                        Text(NSLocalizedString("IN_LIBRARY"))
                            .font(.footnote)
                    }
                    .foregroundStyle(.tint)
                }
            }

            Spacer()
        }
        if let authors = viewModel.details?.authors, !authors.isEmpty {
            Text(authors.joined(separator: "、")).font(.subheadline).foregroundStyle(.secondary)
        }
        if let description = viewModel.details?.description, !description.isEmpty {
            Text(description).font(.subheadline).foregroundStyle(.secondary).textSelection(.enabled)
        }
        }
        .padding(.vertical, 4)
    }

    private func formatMangaSubtitle() -> String {
        var components: [String] = []

        // Add current date (when viewed)
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        components.append(formatter.string(from: Date()))

        // Add size
        components.append(viewModel.manga.formattedSize)

        return components.joined(separator: " • ")
    }

    private func openMangaView(source: AidokuRunner.Source) {
        let viewController = MangaViewController(
            source: source,
            manga: viewModel.manga.toManga(),
            parent: path.rootViewController
        )
        path.push(viewController)
    }

    private func showShareSheet(chapter: DownloadedChapterInfo) {
        Task {
            let identifier = ChapterIdentifier(
                sourceKey: viewModel.manga.sourceId,
                mangaKey: viewModel.manga.mangaId,
                chapterKey: chapter.chapterId
            )
            guard !contentHidden else { return }
            if let url = await DownloadManager.shared.getCompressedFile(for: identifier), !contentHidden {
                let activityViewController = UIActivityViewController(
                    activityItems: [url],
                    applicationActivities: nil
                )
                guard let sourceView = path.rootViewController?.view else { return }
                activityViewController.popoverPresentationController?.sourceView = sourceView
                // manually positioned in top right of screen, near the right navigation bar button
                activityViewController.popoverPresentationController?.sourceRect = CGRect(
                    x: UIScreen.main.bounds.width - 30,
                    y: 60,
                    width: 0,
                    height: 0
                )
                path.present(activityViewController)
            }
        }
    }
}

private struct ChapterRow: View {
    let chapter: DownloadedChapterInfo
    let history: (page: Int, date: Int)?

    var isRead: Bool {
        history?.page == -1
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(chapter.displayTitle)
                    .font(.callout)
                    .lineLimit(1)
                    .foregroundStyle(isRead ? .secondary : .primary)

                // Format like chapter subtitles: Date • Size
                if let subtitle = formatChapterSubtitle() {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            if chapter.failed {
                Image(systemName: "exclamationmark.circle.fill")
                    .imageScale(.small)
                    .foregroundStyle(.orange)
            }
        }
        .contentShape(Rectangle())
    }

    private func formatChapterSubtitle() -> String? {
        var components: [String] = []

        if chapter.failed {
            components.append(NSLocalizedString("DOWNLOAD_INCOMPLETE"))
        }

        // download date
        if let downloadDate = chapter.downloadDate {
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            components.append(formatter.string(from: downloadDate))
        }

        // file size
        components.append(ByteCountFormatter.string(fromByteCount: chapter.size, countStyle: .file))

        // pages read
        if let page = history?.page, page > 0 {
            components.append(String(format: NSLocalizedString("PAGE_X"), page))
        }

        return components.isEmpty ? nil : components.joined(separator: " • ")
    }
}

#Preview {
    DownloadedMangaView(
        manga: DownloadedMangaInfo(
            sourceId: "test",
            mangaId: "test-manga",
            title: "Test Manga",
            coverUrl: nil,
            totalSize: 52428800, // 50 MB
            chapterCount: 12,
            isInLibrary: true
        )
    )
}
