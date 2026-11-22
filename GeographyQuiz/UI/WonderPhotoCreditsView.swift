import SwiftUI

struct WonderPhotoCreditsView: View {
    let wonders: [NaturalWonder]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(wonders.filter { $0.photo != nil }) { wonder in
                if let photo = wonder.photo {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(wonder.nameCs).fontWeight(.semibold)
                        Text(photo.workTitle)
                        Text("Autor: \(photo.author)")
                        Text(photo.changes)
                        if let source = URL(string: photo.sourcePage), let license = URL(string: photo.licenseUrl) {
                            Link("Původní fotografie", destination: source)
                            Link(photo.licenseName, destination: license)
                                .accessibilityIdentifier("wonder.license.\(wonder.id)")
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("wonder.credit.\(wonder.id)")
                }
            }
            if wonders.allSatisfy({ $0.photo == nil }) {
                Text("Fotografie zatím nejsou přidány. Kvíz funguje i bez nich.")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("wonder.photoCredits")
    }
}
