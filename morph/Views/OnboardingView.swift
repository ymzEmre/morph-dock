//
//  OnboardingView.swift
//  morph
//

import SwiftUI

struct OnboardingView: View {
    @Binding var isPresented: Bool
    
    var body: some View {
        VStack(spacing: 30) {
            
            // Header
            VStack(spacing: 12) {
                Text("Welcome to Morph Dock")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                
                Text("Your dock adapts to where you are.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 20)
            
            // Permissions Info
            VStack(alignment: .leading, spacing: 20) {
                FeatureRow(
                    icon: "location.fill",
                    color: .blue,
                    title: "Why we need Location Access",
                    description: "Morph only needs location permission to securely read your connected Wi-Fi network's name (SSID). This is an Apple privacy requirement."
                )
                
                FeatureRow(
                    icon: "shield.fill",
                    color: .green,
                    title: "Your Privacy is Secure",
                    description: "We DO NOT track your GPS coordinates, physical location, or collect any personal data. It's strictly for detecting network changes."
                )
                
                FeatureRow(
                    icon: "macwindow",
                    color: .purple,
                    title: "Auto-Switch Profiles",
                    description: "Once allowed, Morph will automatically change your macOS Dock layout when you connect to your saved networks (Home, Work, etc.)."
                )
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            
            Spacer()
            
            // CTA
            Button {
                withAnimation {
                    isPresented = false
                }
            } label: {
                Text("Get Started")
                    .font(.system(size: 14, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.accentColor)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .padding(30)
        .frame(width: 450, height: 500)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

private struct FeatureRow: View {
    let icon: String
    let color: Color
    let title: String
    let description: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundStyle(color)
                .frame(width: 30)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                
                Text(description)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(2)
            }
        }
    }
}

#Preview {
    OnboardingView(isPresented: .constant(true))
}
