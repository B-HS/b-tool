import SwiftUI

struct SystemGestureConflictSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let conflicts = model.runtime.systemGestureConflicts
        Section("시스템 제스처와 겹침") {
            if conflicts.isEmpty {
                Text("켜 둔 제스처와 겹치는 시스템 제스처가 없습니다.")
                    .foregroundStyle(.secondary)
            }
            ForEach(conflicts) { conflict in
                VStack(alignment: .leading, spacing: 2) {
                    Label {
                        Text(verbatim: conflict.systemGesture.localizedTitle)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                    Text(verbatim: conflict.gestures.map(\.displayName).joined(separator: ", "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            HStack {
                if !conflicts.isEmpty {
                    Text("겹치는 시스템 제스처를 끄거나 FourGesture 제스처의 동작을 바꾸세요.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button("트랙패드 설정 열기") {
                    model.runtime.openTrackpadSettings()
                }
            }
        }
    }
}
