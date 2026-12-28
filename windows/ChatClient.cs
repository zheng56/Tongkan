using System;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Text;
using System.Threading;
using System.Threading.Tasks;

internal sealed class ChatClient : IDisposable
{
    private const int TimeoutSeconds = 85;
    private readonly HttpClient http = new HttpClient(
        new HttpClientHandler { AllowAutoRedirect = false, UseCookies = false })
        { Timeout = TimeSpan.FromSeconds(TimeoutSeconds) };
    private CancellationTokenSource active;

    internal async Task<object> SendAsync(string endpoint, string key, string json)
    {
        var uri = new Uri(endpoint);
        var suffix = json == null ? "/models" : "/chat/completions";
        if (uri.Scheme != Uri.UriSchemeHttps || uri.UserInfo.Length > 0 ||
            uri.Fragment.Length > 0 || uri.Query.Length > 0 ||
            !uri.AbsolutePath.EndsWith(suffix, StringComparison.Ordinal))
            throw new ArgumentException("Invalid endpoint");
        if (active != null) throw new InvalidOperationException("Busy");
        using (var request = new HttpRequestMessage(json == null ? HttpMethod.Get : HttpMethod.Post, uri))
        using (var cancel = new CancellationTokenSource())
        {
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", key);
            if (json != null) request.Content = new StringContent(json, Encoding.UTF8, "application/json");
            active = cancel;
            try
            {
                using (var result = await http.SendAsync(request, cancel.Token))
                {
                    var body = await result.Content.ReadAsStringAsync();
                    return new { status = (int)result.StatusCode, body };
                }
            }
            finally { active = null; }
        }
    }

    internal void Cancel() => active?.Cancel();
    public void Dispose() { Cancel(); http.Dispose(); }
}
