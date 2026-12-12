import GestureCore

protocol BindingEditorGesture: BindableGesture {
    static var editorSections: [BindingEditorSection<Self>] { get }
    var displayName: String { get }
    var summary: String? { get }
}

struct BindingEditorSection<Gesture: BindingEditorGesture>: Identifiable {
    let title: String
    let gestures: [Gesture]

    var id: String {
        title
    }
}
