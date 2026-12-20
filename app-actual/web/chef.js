(() => {
  let audio, lock, awake=false, recognition, command='', status='', generation=0;
  let profile='';
  const alarms=new Map();
  async function wake(){
    if(!awake || document.hidden || !navigator.wakeLock || lock)return;
    try{ const token=await navigator.wakeLock.request('screen');
      if(!awake){await token.release();return;} lock=token;
      token.addEventListener('release',()=>{if(lock===token)lock=null;});
    }catch{}
  }
  function beep(){
    const option=k=>JSON.parse(localStorage.getItem('flutter.'+profile+'sobremesa.notices.'+k));
    const now=new Date(), minute=now.getHours()*60+now.getMinutes(),from=option('from'),to=option('to');
    if(option('timer')===false || (from!==null&&to!==null&&(from<to?minute>=from&&minute<to:from>to&&(minute>=from||minute<to))))return;
    if(!audio)return;
    for(const offset of [0,.38,.76]){
      const osc=audio.createOscillator(),gain=audio.createGain(),t=audio.currentTime+offset;
      osc.frequency.value=740;gain.gain.setValueAtTime(.12,t);gain.gain.exponentialRampToValueAtTime(.001,t+.28);
      osc.connect(gain);gain.connect(audio.destination);osc.start(t);osc.stop(t+.3);
    }
  }
  function stopMic(){generation++;if(recognition){recognition.onend=null;recognition.abort();recognition=null;}command='';}
  document.addEventListener('visibilitychange',wake);
  window.sobremesaChef=(action,value)=>{
    try{switch(action){
      case 'profile':profile=value;window.sobremesaProfile=value;window.refreshAppearance?.();break;
      case 'reset':for(const timer of alarms.values())clearTimeout(timer);alarms.clear();stopMic();window.speechSynthesis?.cancel();break;
      case 'unlock': audio??=new AudioContext();audio.resume().catch(()=>{});break;
      case 'wake': awake=true;wake();break;
      case 'sleep': awake=false;if(lock)lock.release().catch(()=>{});break;
      case 'awake':return lock?'on':'off';
      case 'alarm':{const [key,end]=JSON.parse(value);clearTimeout(alarms.get(key));alarms.delete(key);
        if(end>0)alarms.set(key,setTimeout(()=>{alarms.delete(key);beep();},Math.max(0,end-Date.now())));break;}
      case 'speak':{if(!window.speechSynthesis)return 'unsupported';speechSynthesis.cancel();const u=new SpeechSynthesisUtterance(value);u.lang='es-ES';speechSynthesis.speak(u);break;}
      case 'quiet':window.speechSynthesis?.cancel();break;
      case 'mic':{stopMic();status='';const R=window.SpeechRecognition||window.webkitSpeechRecognition;if(!R)return 'unsupported';
        const version=generation;recognition=new R();recognition.lang='es-ES';recognition.continuous=true;
        recognition.onresult=e=>{if(!window.speechSynthesis?.speaking)command=e.results[e.results.length-1][0].transcript;};
        recognition.onerror=e=>{if(e.error!=='no-speech'){status=e.error;stopMic();}};
        recognition.onend=()=>{if(version===generation && recognition)try{recognition.start();}catch{status='unavailable';stopMic();}};recognition.start();break;}
      case 'off':stopMic();break;
      case 'poll':{const v=status?'!'+status:command;command='';status='';return v;}
    }}catch{return 'unsupported';}return '';
  };
})();
