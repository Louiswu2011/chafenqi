import Testing
@testable import chafenqi

struct SongCoverURLTests {
    @Test(arguments: [0, 12345])
    func maimaiUsesCoverID(_ coverID: Int) {
        let url = MaimaiDataGrabber.getSongCoverUrl(coverId: coverID)

        #expect(url.absoluteString == "https://assets2.lxns.net/maimai/jacket/\(coverID).png")
    }

    @Test(arguments: ["0", "1234"])
    func chunithmUsesMusicID(_ musicID: String) {
        let url = ChunithmDataGrabber.getSongCoverUrl(musicId: musicID)

        #expect(url.absoluteString == "\(SharedValues.apiServerAddress)api/resource/chunithm/cover?musicId=\(musicID)")
    }
}
