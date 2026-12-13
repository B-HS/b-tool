import Foundation

struct DynamicCodingKey: CodingKey {
    let stringValue: String
    let intValue: Int?

    init(stringValue: String) {
        self.stringValue = stringValue
        intValue = nil
    }

    init(intValue: Int) {
        stringValue = String(intValue)
        self.intValue = intValue
    }
}

struct LossyDecodable<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) throws {
        value = try? Value(from: decoder)
    }
}

extension KeyedDecodingContainer {
    func decodeLeniently<Value: Decodable>(_ type: Value.Type, forKey key: Key) -> Value? {
        (try? decodeIfPresent(type, forKey: key)) ?? nil
    }

    func decodeLossyArray<Element: Decodable>(of type: Element.Type, forKey key: Key) -> [Element]? {
        decodeLeniently([LossyDecodable<Element>].self, forKey: key)?.compactMap(\.value)
    }

    func keyCount(forKey key: Key) -> Int {
        (try? nestedContainer(keyedBy: DynamicCodingKey.self, forKey: key))?.allKeys.count ?? 0
    }

    func decodeLossyBindings<Gesture: BindableGesture>(
        of type: Gesture.Type,
        forKey key: Key
    ) -> [Gesture: GestureBinding]? {
        guard let bindings = try? nestedContainer(keyedBy: DynamicCodingKey.self, forKey: key) else {
            return nil
        }
        return bindings.allKeys.reduce(into: [:]) { result, codingKey in
            guard let gesture = Gesture(codingKey: codingKey),
                  let binding = try? bindings.decode(GestureBinding.self, forKey: codingKey) else {
                return
            }
            result[gesture] = binding
        }
    }
}
