import SwiftUI

/// Round (or rounded-square) pictogram for a point type.
/// Colour mode: white symbol on the category colour.
/// "Black icons" mode: black symbol on white with a black ring, so the type is
/// read from the picture alone, never from colour.
struct CategoryIcon: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 28
    /// Glyph weight; its size follows the badge, so large text never pushes it out of the circle.
    var weight: Font.Weight = .bold
    var rounded = false
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        let shape = rounded ? AnyShape(RoundedRectangle(cornerRadius: size * 0.27, style: .continuous))
                            : AnyShape(Circle())
        let mono = settings.monoIcons
        Image(systemName: symbol)
            .font(.system(size: size * 0.46, weight: weight))
            .foregroundStyle(mono ? Color.black : Color.white)
            .frame(width: size, height: size)
            .background(mono ? Color.white : color, in: shape)
            .overlay { if mono { shape.stroke(Color.black, lineWidth: 1.5) } }
    }
}
