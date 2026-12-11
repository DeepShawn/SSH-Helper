import RFB from './rfb.js';

const status = document.getElementById('status');
const desktop = document.getElementById('desktop');
const credentials = document.getElementById('credentials');
const username = document.getElementById('username');
const password = document.getElementById('password');
const textEntry = document.getElementById('text-entry');
const text = document.getElementById('text');
const keyboard = document.getElementById('keyboard');
const fit = document.getElementById('fit');
const ctrlAltDel = document.getElementById('ctrl-alt-del');

const socket = new URL('socket', window.location.href);
socket.protocol = 'ws:';
const viewer = new RFB(desktop, socket.href, {wsProtocols: ['binary']});
viewer.scaleViewport = true;
viewer.resizeSession = false;

function setConnected(connected) {
  for (const button of [keyboard, fit, ctrlAltDel]) button.disabled = !connected;
  if (!connected) textEntry.hidden = true;
}

viewer.addEventListener('connect', () => {
  status.textContent = 'VNC 已连接';
  credentials.hidden = true;
  setConnected(true);
});

viewer.addEventListener('disconnect', (event) => {
  if (!event.detail.clean) status.textContent = 'VNC 已断开，请检查桌面服务和 SSH 转发权限';
  else status.textContent = 'VNC 已断开';
  credentials.hidden = true;
  setConnected(false);
});

viewer.addEventListener('credentialsrequired', (event) => {
  const types = event.detail.types;
  if (types.some((type) => type !== 'username' && type !== 'password')) {
    status.textContent = '此 VNC 认证方式需要其他客户端';
    return;
  }
  document.getElementById('user-label').hidden = !types.includes('username');
  document.getElementById('password-label').hidden = !types.includes('password');
  credentials.hidden = false;
  status.textContent = '请输入 VNC 凭据';
});

credentials.addEventListener('submit', (event) => {
  event.preventDefault();
  viewer.sendCredentials({username: username.value, password: password.value});
  credentials.reset();
  credentials.hidden = true;
});

fit.addEventListener('click', () => {
  viewer.scaleViewport = !viewer.scaleViewport;
  viewer.clipViewport = !viewer.scaleViewport;
  viewer.dragViewport = !viewer.scaleViewport;
  fit.textContent = viewer.scaleViewport ? '实际大小' : '适应窗口';
});
ctrlAltDel.addEventListener('click', () => viewer.sendCtrlAltDel());
keyboard.addEventListener('click', () => {
  textEntry.hidden = !textEntry.hidden;
  if (!textEntry.hidden) text.focus();
});
document.getElementById('dismiss').addEventListener('click', () => {
  textEntry.hidden = true;
  viewer.focus();
});

const specialKeys = [['enter', 0xff0d, 'Enter'], ['escape', 0xff1b, 'Escape'], ['backspace', 0xff08, 'Backspace']];
for (const [button, keysym, code] of specialKeys) {
  document.getElementById(button).addEventListener('click', () => viewer.sendKey(keysym, code));
}
textEntry.addEventListener('submit', (event) => {
  event.preventDefault();
  for (const letter of text.value) {
    const point = letter.codePointAt(0);
    viewer.sendKey(point <= 0xff ? point : 0x01000000 | point);
  }
  textEntry.reset();
  text.focus();
});
