import SwiftUI
import AppKit

struct ChatBubbleMessage: Identifiable {
    enum Role {
        case user
        case assistant
    }

    let id = UUID()
    let role: Role
    let text: String
}

@MainActor
final class ChatViewModel: ObservableObject {
    @Published var messages: [ChatBubbleMessage] = []
    @Published var draft: String = ""
    @Published var remaining: Int
    @Published var hasAPIKey: Bool
    @Published var petName: String
    @Published var avatarImage: NSImage?
    @Published var isSending = false
    @Published var errorText: String?

    let configPath = DeepSeekConfigStore.displayPath

    private var history: [ChatTurn] = []
    private let consumeQuota: () -> Bool
    private let requestFeed: () -> Void
    private let configureKey: () -> Void

    init(remaining: Int,
         hasAPIKey: Bool,
         petName: String,
         avatarImage: NSImage?,
         onConsumeQuota: @escaping () -> Bool,
         onRequestFeed: @escaping () -> Void,
         onConfigureKey: @escaping () -> Void) {
        self.remaining = remaining
        self.hasAPIKey = hasAPIKey
        self.petName = petName
        self.avatarImage = avatarImage
        self.consumeQuota = onConsumeQuota
        self.requestFeed = onRequestFeed
        self.configureKey = onConfigureKey
        self.messages = [
            ChatBubbleMessage(
                role: .assistant,
                text: "打工人，今天想聊点什么？喂我白米饭，心情好的话会给你加 0～2 次 AI 对话额度。"
            )
        ]
    }

    var canSend: Bool {
        hasAPIKey && remaining > 0 && !isSending &&
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func update(remaining: Int, hasAPIKey: Bool) {
        self.remaining = remaining
        self.hasAPIKey = hasAPIKey
        if hasAPIKey {
            self.errorText = nil
        }
    }

    func updatePersonalization(name: String, avatar: NSImage?) {
        self.petName = name
        self.avatarImage = avatar
    }

    func requestFood() {
        requestFeed()
    }

    func openConfiguration() {
        configureKey()
    }

    func send() {
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return }
        guard hasAPIKey else {
            errorText = "还没有配置 DeepSeek API Key。"
            return
        }
        guard remaining > 0 else {
            errorText = "对话次数用完了。先喂我一碗白米饭，看心情给你加 0～2 次。"
            return
        }
        guard !isSending else { return }

        errorText = nil
        draft = ""
        isSending = true
        messages.append(ChatBubbleMessage(role: .user, text: question))
        history.append(ChatTurn(role: .user, content: question))
        trimHistory()

        Task { @MainActor [weak self] in
            guard let self = self else { return }
            do {
                let answer = try await DeepSeekClient.complete(history: self.history, name: self.petName)
                if self.consumeQuota() {
                    self.history.append(ChatTurn(role: .assistant, content: answer))
                    self.messages.append(ChatBubbleMessage(role: .assistant, text: answer))
                    self.trimHistory()
                } else {
                    self.removeLastUserTurnFromHistory()
                    self.errorText = "对话次数用完了，这题先欠着。喂饭后再来问吧。"
                }
            } catch {
                self.removeLastUserTurnFromHistory()
                if let clientError = error as? DeepSeekClientError,
                   case .missingAPIKey = clientError {
                    self.hasAPIKey = false
                }
                self.errorText = error.localizedDescription
            }
            self.isSending = false
        }
    }

    private func removeLastUserTurnFromHistory() {
        if history.last?.role == .user {
            history.removeLast()
        }
    }

    private func trimHistory() {
        if history.count > 16 {
            history.removeFirst(history.count - 16)
        }
    }
}

struct ChatView: View {
    @ObservedObject var model: ChatViewModel
    @FocusState private var inputFocused: Bool

    private let ink = Color(red: 0.13, green: 0.19, blue: 0.32)
    private let muted = Color(red: 0.37, green: 0.46, blue: 0.61)
    private let accent = Color(red: 0.24, green: 0.43, blue: 0.82)
    private let paper = Color(red: 0.95, green: 0.97, blue: 1.00)

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.5)
            banner
            transcript
            composer
            footer
        }
        .background(paper)
        .frame(minWidth: 470, minHeight: 540)
        .onAppear { inputFocused = model.hasAPIKey && model.remaining > 0 }
    }

    private var header: some View {
        HStack(spacing: 11) {
            avatar(size: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text(model.petName)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(ink)
                Text("DeepSeek V4.1 Flash · 打工人陪聊")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(muted)
            }
            Spacer()
            Text("剩余 \(model.remaining) 次")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(model.remaining > 0 ? accent : Color.orange)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule(style: .continuous)
                        .fill((model.remaining > 0 ? accent : Color.orange).opacity(0.10))
                )
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(
            LinearGradient(
                colors: [Color.white.opacity(0.8), Color(red: 0.89, green: 0.94, blue: 1.0).opacity(0.7)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    @ViewBuilder
    private var banner: some View {
        if !model.hasAPIKey {
            notice(
                icon: "key.fill",
                title: "还没有配置 DeepSeek API Key",
                detail: "密钥只保存在本机，不会进入 Git。",
                buttonTitle: "配置 API Key",
                action: model.openConfiguration
            )
        } else if model.remaining <= 0 {
            notice(
                icon: "takeoutbag.and.cup.and.straw.fill",
                title: "对话次数用完了",
                detail: "喂一碗白米饭，心情好会随机增加 0～2 次。",
                buttonTitle: "去喂饭",
                action: model.requestFood
            )
        } else if let errorText = model.errorText {
            HStack(alignment: .top, spacing: 7) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.orange)
                Text(errorText)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color(red: 0.48, green: 0.29, blue: 0.18))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(Color(red: 1.0, green: 0.95, blue: 0.85))
        }
    }

    private func notice(icon: String,
                        title: String,
                        detail: String,
                        buttonTitle: String,
                        action: @escaping () -> Void) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundStyle(accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(ink)
                Text(detail)
                    .font(.system(size: 10.5))
                    .foregroundStyle(muted)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: action) {
                Text(buttonTitle)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(accent))
            }
            .buttonStyle(.plain)
            .fixedSize()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(Color(red: 0.91, green: 0.95, blue: 1.0))
    }

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(model.messages) { message in
                        messageRow(message)
                    }
                    if model.isSending {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                            Text("\(model.petName)正在海里思考……")
                                .font(.system(size: 11.5))
                                .foregroundStyle(muted)
                        }
                        .padding(.leading, 38)
                    }
                    Color.clear.frame(height: 1).id("chat-bottom")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
            }
            .onChange(of: model.messages.count) { _ in
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo("chat-bottom", anchor: .bottom)
                }
            }
            .onChange(of: model.isSending) { _ in
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo("chat-bottom", anchor: .bottom)
                }
            }
        }
    }

    private func messageRow(_ message: ChatBubbleMessage) -> some View {
        HStack(alignment: .top, spacing: 8) {
            if message.role == .assistant {
                avatar(size: 27)
            } else {
                Spacer(minLength: 40)
            }

            Text(message.text)
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(message.role == .user ? Color.white : ink)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(message.role == .user ? accent : Color.white)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(
                            message.role == .assistant ? accent.opacity(0.08) : Color.clear,
                            lineWidth: 1
                        )
                )
                .frame(maxWidth: 360, alignment: .leading)

            if message.role == .assistant {
                Spacer(minLength: 30)
            }
        }
    }

    private var composer: some View {
        VStack(spacing: 0) {
            Divider().opacity(0.4)
            HStack(spacing: 8) {
                TextField("问问\(model.petName)……", text: $model.draft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .foregroundStyle(ink)
                    .frame(maxWidth: .infinity)
                    .focused($inputFocused)
                    .onSubmit { model.send() }
                    .disabled(model.isSending || !model.hasAPIKey)

                Button(action: model.send) {
                    Image(systemName: model.isSending ? "hourglass" : "paperplane.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(model.canSend ? accent : Color.gray.opacity(0.45)))
                }
                .buttonStyle(.plain)
                .fixedSize()
                .disabled(!model.canSend)
                .help("发送（Enter）")
            }
            .padding(.leading, 14)
            .padding(.trailing, 7)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(accent.opacity(0.16), lineWidth: 1)
            )
            .padding(.horizontal, 16)
            .padding(.top, 11)
            .padding(.bottom, 8)
        }
        .background(Color.white.opacity(0.42))
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Text("每问一次消耗 1 次额度")
            Spacer()
            Text("喂白米饭可随机 +0～2 次")
        }
        .font(.system(size: 10))
        .foregroundStyle(muted.opacity(0.9))
        .padding(.horizontal, 17)
        .padding(.bottom, 10)
        .padding(.top, 2)
    }

    @ViewBuilder
    private func avatar(size: CGFloat) -> some View {
        if let image = model.avatarImage ?? ChatAssets.avatar {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.white, lineWidth: 2))
                .shadow(color: accent.opacity(0.15), radius: 3, y: 1)
        } else {
            ZStack {
                Circle().fill(accent.opacity(0.16))
                Text("鲸").font(.system(size: size * 0.42, weight: .bold)).foregroundStyle(accent)
            }
            .frame(width: size, height: size)
        }
    }
}

private enum ChatAssets {
    static let avatar: NSImage? = {
        if let url = Bundle.main.resourceURL?
            .appendingPathComponent("web/assets/avatar.png"),
           let image = NSImage(contentsOf: url) {
            return image
        }
        // Development helper for the standalone preview renderer.
        let local = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("assets/avatar.png")
        return NSImage(contentsOf: local)
    }()
}

@MainActor
final class ChatWindowController: NSWindowController {
    let model: ChatViewModel

    init(remaining: Int,
         hasAPIKey: Bool,
         petName: String,
         avatarImage: NSImage?,
         onConsumeQuota: @escaping () -> Bool,
         onRequestFeed: @escaping () -> Void,
         onConfigureKey: @escaping () -> Void) {
        let model = ChatViewModel(
            remaining: remaining,
            hasAPIKey: hasAPIKey,
            petName: petName,
            avatarImage: avatarImage,
            onConsumeQuota: onConsumeQuota,
            onRequestFeed: onRequestFeed,
            onConfigureKey: onConfigureKey
        )
        self.model = model

        let hostingController = NSHostingController(rootView: ChatView(model: model))
        let window = NSWindow(contentViewController: hostingController)
        window.title = "\(petName) · DeepSeek AI 对话"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isReleasedWhenClosed = false
        window.titlebarAppearsTransparent = true
        window.backgroundColor = NSColor(calibratedRed: 0.95, green: 0.97, blue: 1.0, alpha: 1.0)
        window.setContentSize(NSSize(width: 530, height: 620))
        window.minSize = NSSize(width: 470, height: 540)
        window.center()
        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func present() {
        NSApp.activate(ignoringOtherApps: true)
        window?.title = "\(model.petName) · DeepSeek AI 对话"
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    func update(remaining: Int, hasAPIKey: Bool) {
        model.update(remaining: remaining, hasAPIKey: hasAPIKey)
    }

    func updatePersonalization(name: String, avatarImage: NSImage?) {
        model.updatePersonalization(name: name, avatar: avatarImage)
        window?.title = "\(name) · DeepSeek AI 对话"
    }
}
