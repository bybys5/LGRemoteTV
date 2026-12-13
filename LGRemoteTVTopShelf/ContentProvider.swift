import TVServices

final class ContentProvider: TVTopShelfContentProvider {
    private struct QuickAction {
        let id: String
        let title: String
        let imageResource: String
        let urlString: String
    }

    private let actions: [QuickAction] = [
        QuickAction(
            id: "mute",
            title: "静音 / 取消静音",
            imageResource: "card_mute",
            urlString: "lgremotetv://action/mute"
        ),
        QuickAction(
            id: "mode_game",
            title: "切换游戏模式",
            imageResource: "card_game",
            urlString: "lgremotetv://action/mode/game"
        ),
        QuickAction(
            id: "mode_standard",
            title: "切换标准模式",
            imageResource: "card_standard",
            urlString: "lgremotetv://action/mode/standard"
        ),
        QuickAction(
            id: "mode_eco",
            title: "切换 Eco 模式",
            imageResource: "card_eco",
            urlString: "lgremotetv://action/mode/eco"
        ),
        QuickAction(
            id: "mode_cinema",
            title: "切换直播模式",
            imageResource: "card_cinema",
            urlString: "lgremotetv://action/mode/cinema"
        ),
    ]

    override func loadTopShelfContent() async -> (any TVTopShelfContent)? {
        let items: [TVTopShelfSectionedItem] = actions.compactMap { act in
            guard let url = URL(string: act.urlString) else { return nil }
            let item = TVTopShelfSectionedItem(identifier: act.id)
            item.title = act.title
            item.imageShape = .hdtv

            if let imgURL = Bundle.main.url(forResource: act.imageResource, withExtension: "png") {
                item.setImageURL(imgURL, for: .screenScale1x)
                item.setImageURL(imgURL, for: .screenScale2x)
            }

            let action = TVTopShelfAction(url: url)
            item.displayAction = action
            item.playAction = action
            return item
        }

        let section = TVTopShelfItemCollection(items: items)
        section.title = "LG 电视快捷控制"
        return TVTopShelfSectionedContent(sections: [section])
    }
}
