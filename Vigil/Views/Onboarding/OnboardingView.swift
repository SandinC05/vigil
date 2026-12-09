import SwiftUI

/// 5-step first-run flow.
///
/// Visual structure per step:
/// ```
///   ┌───────────────────────────────────┐
///   │ progress dots • • • • •           │  (hidden on welcome)
///   │                                   │
///   │          [step body]              │
///   │                                   │
///   │ [Back]              [Continue]    │  (Back hidden on welcome)
///   └───────────────────────────────────┘
/// ```
///
/// Body is picked by `viewModel.step`. Transitions between steps
/// slide horizontally so the user feels they're moving through a
/// flow, not cycling modes.
struct OnboardingView: View {
    @StateObject private var viewModel = OnboardingViewModel()
    @EnvironmentObject private var loc: LocalizationService
    @EnvironmentObject private var appState: AppState

    /// Called when the user is done and the window should dismiss.
    let onDone: () -> Void

    var body: some View {
        ZStack {
            backgroundGradient
            VStack(spacing: 0) {
                if viewModel.step != .welcome {
                    ProgressDots(
                        total: OnboardingViewModel.Step.total,
                        current: viewModel.step.index
                    )
                    .padding(.top, 20)
                }

                ZStack {
                    body(for: viewModel.step)
                        .id(viewModel.step)
                        .transition(slideTransition)
                }
                .frame(maxHeight: .infinity)

                footer
                    .padding(.horizontal, 32)
                    .padding(.bottom, 22)
            }
        }
        .frame(width: 520, height: 480)
        .onAppear {
            viewModel.onFinish = onDone
        }
    }

    // MARK: - Background

    private var backgroundGradient: some View {
        LinearGradient(
            colors: [
                Color(red: 0.06, green: 0.07, blue: 0.09),
                Color(red: 0.11, green: 0.12, blue: 0.16)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    /// Slides left going forward, right going back — keyed off the
    /// step's raw ordering. We detect direction by whether the
    /// incoming index is greater than the outgoing one, which
    /// SwiftUI gives us via the `.id(viewModel.step)` on the ZStack.
    private var slideTransition: AnyTransition {
        .asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)
        )
    }

    // MARK: - Step body

    @ViewBuilder
    private func body(for step: OnboardingViewModel.Step) -> some View {
        switch step {
        case .welcome:   welcomeStep
        case .language:  languageStep
        case .mode:      modeStep
        case .autostart: autostartStep
        case .install:   installStep
        }
    }

    // MARK: Welcome

    private var welcomeStep: some View {
        VStack(spacing: 22) {
            Spacer(minLength: 0)
            WelcomeLogo()
            VStack(spacing: 6) {
                Text(loc.t(.onboarding_welcome_title))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(loc.t(.onboarding_welcome_tagline))
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.65))
                    .multilineTextAlignment(.center)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 40)
    }

    // MARK: Language

    private var languageStep: some View {
        VStack(spacing: 20) {
            stepHeader(
                title: loc.t(.onboarding_language_title),
                subtitle: loc.t(.onboarding_language_subtitle)
            )
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 6) {
                    ForEach(Language.allCases) { lang in
                        languageRow(lang)
                    }
                }
            }
            .frame(maxHeight: 240)
        }
        .padding(.horizontal, 40)
    }

    private func languageRow(_ lang: Language) -> some View {
        let selected = loc.language == lang
        return Button {
            loc.language = lang
        } label: {
            HStack {
                Text(lang.displayName)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundStyle(.white.opacity(selected ? 0.98 : 0.85))
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(accentColor)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white.opacity(selected ? 0.10 : 0.05))
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: Mode

    private var modeStep: some View {
        VStack(spacing: 20) {
            stepHeader(
                title: loc.t(.onboarding_mode_title),
                subtitle: loc.t(.onboarding_mode_subtitle)
            )
            VStack(spacing: 8) {
                ForEach(VigilMode.allCases) { mode in
                    modeCard(mode)
                }
            }
            Text(loc.t(.onboarding_mode_footer))
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.5))
                .multilineTextAlignment(.center)
                .padding(.top, 2)
        }
        .padding(.horizontal, 40)
    }

    private func modeCard(_ mode: VigilMode) -> some View {
        let selected = viewModel.pickedMode == mode
        let isGuard = mode == .guardMode
        return Button {
            viewModel.pickedMode = mode
        } label: {
            HStack(alignment: .center, spacing: 12) {
                Circle()
                    .fill(mode.tint)
                    .frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(loc.t(mode.localizationKey))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                        if isGuard {
                            Text(loc.t(.onboarding_mode_recommended))
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(accentColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule().fill(accentColor.opacity(0.15))
                                )
                        }
                    }
                    Text(loc.t(mode.summaryKey))
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.62))
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(accentColor)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.white.opacity(selected ? 0.10 : 0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(
                                selected ? accentColor.opacity(0.4) : .clear,
                                lineWidth: 1
                            )
                    )
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: Autostart

    private var autostartStep: some View {
        VStack(spacing: 20) {
            stepHeader(
                title: loc.t(.onboarding_autostart_title),
                subtitle: nil
            )
            Text(loc.t(.onboarding_autostart_body))
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)

            Toggle(isOn: $viewModel.pickedLaunchAtLogin) {
                HStack(spacing: 8) {
                    Image(systemName: "power")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(accentColor)
                    Text(loc.t(.onboarding_autostart_toggle))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                }
            }
            .toggleStyle(.switch)
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.white.opacity(0.06))
            )
        }
        .padding(.horizontal, 40)
    }

    // MARK: Install

    @ViewBuilder
    private var installStep: some View {
        switch viewModel.installState {
        case .idle:
            installIdleStep
        case .installing:
            installingStep
        case .installed:
            installedStep
        case .failed(let message):
            failedStep(message: message)
        }
    }

    private var installIdleStep: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle().fill(accentColor.opacity(0.15)).frame(width: 96, height: 96)
                Image(systemName: "link")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(accentColor)
            }
            stepHeader(
                title: loc.t(.onboarding_install_title),
                subtitle: nil
            )
            Text(loc.t(.onboarding_install_body))
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.68))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 40)
    }

    private var installingStep: some View {
        VStack(spacing: 16) {
            ProgressView().progressViewStyle(.circular).tint(.white)
            Text(loc.t(.onboarding_installing_title))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
            Text(loc.t(.onboarding_installing_body))
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.5))
        }
    }

    private var installedStep: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle().fill(Color.green.opacity(0.2)).frame(width: 96, height: 96)
                Image(systemName: "checkmark")
                    .font(.system(size: 40, weight: .bold))
                    .foregroundStyle(.green)
            }
            Text(loc.t(.onboarding_installed_title))
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(loc.t(.onboarding_installed_body))
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.6))
                .multilineTextAlignment(.center)
        }
    }

    private func failedStep(message: String) -> some View {
        VStack(spacing: 12) {
            ZStack {
                Circle().fill(Color.red.opacity(0.2)).frame(width: 80, height: 80)
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(.red)
            }
            Text(loc.t(.onboarding_failed_title))
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.68))
                .multilineTextAlignment(.center)
                .lineLimit(4)
                .padding(.horizontal, 40)
        }
    }

    // MARK: - Footer (Back / Continue or contextual variants)

    @ViewBuilder
    private var footer: some View {
        HStack(spacing: 10) {
            if viewModel.step != .welcome && !isFooterHiddenDuringInstall {
                backButton
            }
            Spacer(minLength: 0)
            primaryButton
        }
    }

    /// During the `.installing` and `.installed` sub-states we don't
    /// show any footer buttons — the user can't do anything until
    /// the process finishes (and installed auto-dismisses).
    private var isFooterHiddenDuringInstall: Bool {
        if viewModel.step != .install { return false }
        switch viewModel.installState {
        case .installing, .installed: return true
        default: return false
        }
    }

    private var backButton: some View {
        Button(action: viewModel.back) {
            Text(loc.t(.onboarding_back))
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    Color.white.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
                .foregroundStyle(.white.opacity(0.85))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var primaryButton: some View {
        if viewModel.step == .install {
            installFooterButton
        } else {
            continueButton
        }
    }

    private var continueButton: some View {
        Button(action: viewModel.next) {
            Text(loc.t(.onboarding_continue))
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .background(
                    accentColor,
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
                .foregroundStyle(.black.opacity(0.92))
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.defaultAction)
    }

    @ViewBuilder
    private var installFooterButton: some View {
        switch viewModel.installState {
        case .idle:
            Button { viewModel.commitAndInstall(appState: appState) } label: {
                Text(loc.t(.onboarding_install_cta))
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(
                        accentColor,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .foregroundStyle(.black.opacity(0.92))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
        case .failed:
            HStack(spacing: 10) {
                Button(action: viewModel.retryInstall) {
                    Text(loc.t(.onboarding_retry))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(
                            accentColor,
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                        .foregroundStyle(.black.opacity(0.92))
                }
                .buttonStyle(.plain)
                Button(action: viewModel.finish) {
                    Text(loc.t(.onboarding_skip))
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(
                            Color.white.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                        .foregroundStyle(.white.opacity(0.8))
                }
                .buttonStyle(.plain)
            }
        default:
            EmptyView()
        }
    }

    // MARK: - Shared helpers

    private func stepHeader(title: String, subtitle: String?) -> some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var accentColor: Color {
        Color(red: 0.30, green: 1.0, blue: 0.59)
    }
}

/// Small row of dots showing onboarding progress. Current dot is
/// wider and filled with the accent color.
private struct ProgressDots: View {
    let total: Int
    let current: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<total, id: \.self) { idx in
                let isCurrent = idx == current
                let isPast = idx < current
                Capsule()
                    .fill(isPast
                          ? Color.white.opacity(0.35)
                          : isCurrent
                            ? Color(red: 0.30, green: 1.0, blue: 0.59)
                            : Color.white.opacity(0.15))
                    .frame(width: isCurrent ? 18 : 6, height: 6)
                    .animation(.smooth(duration: 0.3), value: isCurrent)
            }
        }
    }
}

/// Animated welcome logo — the invader fades and scales in with a
/// soft green bloom, and "Vigil" types out below it character by
/// character on the first appearance.
private struct WelcomeLogo: View {
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 16) {
            VigilLogoView(size: 96)
                .opacity(appeared ? 1 : 0)
                .scaleEffect(appeared ? 1 : 0.7)
                .shadow(
                    color: Color(red: 0.30, green: 1.0, blue: 0.59).opacity(appeared ? 0.35 : 0),
                    radius: appeared ? 24 : 0
                )
                .onAppear {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.7).delay(0.05)) {
                        appeared = true
                    }
                }
        }
    }
}
