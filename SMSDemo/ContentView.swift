import MessageUI
import SwiftUI

struct ContentView: View {
    // Mail
    @State private var mailTo = ""
    @State private var mailSubject = "Hello from SMSDemo"
    @State private var mailBody = "This email was sent through Mailgun."
    @State private var isSendingMail = false
    @State private var mailResult: String?

    // SMS
    @State private var smsTo = ""
    @State private var smsBody = "Hello from SMSDemo."
    @State private var isShowingComposer = false
    @State private var smsResult: String?

    private var canSendText: Bool { MFMessageComposeViewController.canSendText() }

    var body: some View {
        NavigationStack {
            Form {
                Section("Send Mail") {
                    TextField("To", text: $mailTo)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.emailAddress)
                    TextField("Subject", text: $mailSubject)
                    TextField("Message", text: $mailBody, axis: .vertical)
                        .lineLimit(3...6)

                    Button {
                        Task { await sendMail() }
                    } label: {
                        HStack {
                            Label("Send Mail", systemImage: "envelope.fill")
                            if isSendingMail {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    .disabled(isSendingMail || mailTo.trimmingCharacters(in: .whitespaces).isEmpty)

                    if let mailResult {
                        Text(mailResult)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Send SMS") {
                    TextField("To", text: $smsTo)
                        .keyboardType(.phonePad)
                    TextField("Message", text: $smsBody, axis: .vertical)
                        .lineLimit(3...6)

                    Button {
                        isShowingComposer = true
                    } label: {
                        Label("Send SMS", systemImage: "message.fill")
                    }
                    .disabled(!canSendText)

                    if let smsResult {
                        Text(smsResult)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else if !canSendText {
                        Text("SMS is not available on this device.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Mail & SMS")
            .sheet(isPresented: $isShowingComposer) {
                MessageComposerView(
                    recipients: smsTo.isEmpty ? [] : [smsTo],
                    body: smsBody
                ) { result in
                    isShowingComposer = false
                    switch result {
                    case .sent: smsResult = "Sent"
                    case .cancelled: smsResult = "Cancelled"
                    case .failed: smsResult = "Failed"
                    @unknown default: smsResult = "Unknown result"
                    }
                }
            }
        }
    }

    private func sendMail() async {
        isSendingMail = true
        defer { isSendingMail = false }
        mailResult = nil

        let email = OutgoingEmail(
            to: mailTo.split(separator: ",").map(String.init),
            subject: mailSubject,
            text: mailBody
        )
        do {
            try await MailService().send(email)
            mailResult = "Sent"
        } catch {
            mailResult = "Failed: \(error.localizedDescription)"
        }
    }
}

#Preview {
    ContentView()
}
