using System;
using System.Linq;
using System.Speech.Recognition;
using System.Speech.Synthesis;
using System.Threading.Tasks;

internal sealed class Voice : IDisposable
{
    private SpeechSynthesizer speaker;
    private SpeechRecognitionEngine listener;
    private const int SilenceSeconds = 8;
    private const int DictationSeconds = 45;

    internal async Task<string> DictateAsync()
    {
        if (listener != null) throw new InvalidOperationException();
        var engine = SpeechRecognitionEngine.InstalledRecognizers()
            .FirstOrDefault(item => item.Culture.Name.StartsWith("zh",StringComparison.OrdinalIgnoreCase));
        if (engine == null) throw new NotSupportedException();
        using (var recognition = new SpeechRecognitionEngine(engine))
        {
            var done = new TaskCompletionSource<string>(TaskCreationOptions.RunContinuationsAsynchronously);
            recognition.InitialSilenceTimeout = TimeSpan.FromSeconds(SilenceSeconds);
            recognition.LoadGrammar(new DictationGrammar());
            recognition.SetInputToDefaultAudioDevice();
            recognition.RecognizeCompleted += (sender, args) =>
            {
                if (args.Error != null) done.TrySetException(args.Error);
                else done.TrySetResult(args.Cancelled ? "" : args.Result?.Text ?? "");
            };
            listener = recognition;
            try
            {
                recognition.RecognizeAsync(RecognizeMode.Single);
                if (await Task.WhenAny(done.Task, Task.Delay(TimeSpan.FromSeconds(DictationSeconds))) != done.Task)
                {
                    recognition.RecognizeAsyncCancel();
                    throw new TimeoutException();
                }
                return await done.Task;
            }
            finally { listener = null; }
        }
    }
    internal void Stop() => listener?.RecognizeAsyncStop();
    internal void Speak(string text)
    {
        speaker?.SpeakAsyncCancelAll();
        if (String.IsNullOrWhiteSpace(text)) return;
        if (speaker == null)
        {
            speaker = new SpeechSynthesizer();
            var chinese = speaker.GetInstalledVoices().FirstOrDefault(v =>
                v.Enabled && v.VoiceInfo.Culture.Name.StartsWith("zh",StringComparison.OrdinalIgnoreCase));
            if (chinese != null) speaker.SelectVoice(chinese.VoiceInfo.Name);
        }
        speaker.SpeakAsync(text);
    }
    public void Dispose() { listener?.RecognizeAsyncCancel(); speaker?.Dispose(); }
}
