import SwiftUI

@MainActor
enum APICheck {
    static func run() async throws {
        try endpoints()
        try catalog()
        try await rotation()
        try await edits()
        print("Passed API site selection, request isolation, credential recovery, form reset and restart checks")
    }

    private static func endpoints() throws {
        for value in ["https://test.invalid","https://test.invalid/v1/","https://test.invalid/v1/chat/completions"] {
            let url = try APISite.normalizeURL(value)
            assert(url == "https://test.invalid/v1")
        }
        for invalid in ["http://test.invalid","https://u:p@test.invalid","https://test.invalid/?key=x",
                        "https://test.invalid/#example","", "https://a b.test"] {
            assert((try? APISite.normalizeURL(invalid)) == nil)
        }
        let items = try APITransport.parseModels(Data(#"{"data":[{"id":"b"},{"id":"a"},{"id":"a"}]}"#.utf8))
        assert(items == ["a","b"])
        let probe = try APITransport.testRequest(.comfly)
        assert(probe.url?.absoluteString == "https://ai.comfly.org/v1/chat/completions")
        let text = String(decoding:probe.httpBody!,as:UTF8.self)
        assert(text.contains("Reply only OK") && !text.contains("image_url"))
        let signed = try APITransport.authorize(probe,key:" test-only ")
        assert(signed.value(forHTTPHeaderField:"Authorization") == "Bearer test-only")
        assert((try? APITransport.authorize(probe,key:"invalid\nvalue")) == nil)
        for code in [301,307,401,404,429,500] {
            do { try APITransport.validate(code); assertionFailure() }
            catch is AssistantError { continue }
        }
    }

    private static func catalog() throws {
        let suite = "APIProfileCheck." + UUID().uuidString
        let defaults = UserDefaults(suiteName:suite)!
        defer { defaults.removePersistentDomain(forName:suite) }
        let library = ModelLibrary(defaults:defaults,useCache:false)
        var first = APISite.blank()
        first.name = "A"; first.base = "https://a.invalid/v1"; first.model = "a-model"
        var second = APISite.blank()
        second.name = "B"; second.base = "https://b.invalid/custom"; second.model = "b-model"
        for site in [first,second,first] {
            try library.activate(site)
            let selected = ModelLibrary(defaults:defaults,useCache:false).selected!
            assert(selected.id == site.model && selected.site == site)
            let request = try Tutor.makeRequest(.init(study:Study(),question:"test",previous:"",summary:false,sendImages:false,model:selected))
            assert(request.url?.absoluteString == site.base + "/chat/completions")
            let body = try JSONSerialization.jsonObject(with:request.httpBody!) as! [String:Any]
            assert(body["model"] as? String == site.model && request.value(forHTTPHeaderField:"Authorization") == nil)
            assert((try? Tutor.makeRequest(.init(study:Study(),question:"test",previous:"",summary:false,sendImages:true,model:selected))) == nil)
        }
        assert(library.sites.count == 2 && library.sites[1].model == "b-model")
        var spoof = first
        spoof.base = second.base
        do { try library.activate(spoof); assertionFailure() } catch is AssistantError { assert(library.active == first) }
        try library.activate(library.builtInSite)
        assert(library.selected?.id == StudyModel.gptID && library.active.builtIn)
    }

    private static func rotation() async throws {
        var keys: [String] = []
        var restarts: [String] = []
        let mock = APIActivation(read:{ _ in "previous" },save:{ key,_ in keys.append(key) },restart:{ key in
            restarts.append(key)
            if key == "bad" { throw AssistantError("offline") }
        })
        try await mock.apply("other",to:.blank())
        assert(restarts.isEmpty && keys == ["other"])
        do { try await mock.apply("bad",to:.comfly); assertionFailure() }
        catch is AssistantError { assert(restarts == ["bad","previous"] && keys == ["other"]) }
        try await mock.apply("fresh",to:.comfly)
        assert(keys.last == "fresh" && restarts.last == "fresh")
        var denied = mock
        denied.save = { _,_ in throw AssistantError("denied") }
        do { try await denied.apply("another",to:.comfly); assertionFailure() }
        catch is AssistantError { assert(restarts.last == "previous") }
    }

    private static func edits() async throws {
        let editor = APIEditor(ModelLibrary(useCache:false))
        editor.edit(.blank())
        editor.site.name = "test"
        editor.site.base = "http://insecure.invalid"
        editor.site.model = "a"
        editor.site.vision = true
        editor.site.model = "b"
        assert(!editor.site.vision)
        editor.key = "not-real"
        await editor.run(.apply)
        assert(editor.warning && !editor.verified && editor.adding)
        editor.edit(.comfly)
        assert(editor.key.isEmpty && !editor.adding)
    }
}
