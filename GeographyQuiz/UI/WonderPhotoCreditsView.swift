import SwiftUI

struct WonderPhotoCreditsView: View {
    let wonders: [NaturalWonder]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Snímky jsou poskytovány pod uvedenými licencemi. Náhledy byly zmenšeny, bez dalších obrazových úprav.")
            ForEach(wonders.filter { $0.photo != nil }) { wonder in
                if let photo = wonder.photo {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(wonder.nameCs).fontWeight(.semibold)
                        Text(photo.workTitle)
                        Text("Autor: \(photo.author)")
                        if let attribution = photo.attribution, !attribution.isEmpty { Text(attribution) }
                        Text(photo.changes)
                        if let source = URL(string: photo.sourcePage), let license = URL(string: photo.licenseUrl) {
                            SourceLink("Původní fotografie", destination: source)
                            SourceLink(photo.licenseName, destination: license)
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
