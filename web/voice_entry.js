// Start only after the user presses the microphone in the entry dialog.
(() => {
  let active;
  window.doctorVoice = {
    supported: () => !!(window.SpeechRecognition || window.webkitSpeechRecognition),
    stop: () => active?.abort(),
    listen: () => new Promise((resolve, reject) => {
      const Recognition = window.SpeechRecognition || window.webkitSpeechRecognition;
      const speech = new Recognition();
      active?.abort();
      active = speech;
      speech.lang = 'vi-VN';
      speech.continuous = false;
      speech.interimResults = false;
      const timer = setTimeout(() => { speech.abort(); reject(Error('timeout')); }, 18000);
      speech.onresult = e => resolve(e.results[0][0].transcript);
      speech.onerror = e => reject(Error(e.error));
      speech.onend = () => {
        clearTimeout(timer);
        if (active === speech) active = null;
        reject(Error('no result'));
      };
      speech.start();
    })
  };
})();
