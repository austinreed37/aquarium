// Local companion for the idea book. No general file server or command endpoint.
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const {randomBytes, createHash} = require('node:crypto');
const {execFile} = require('node:child_process');
const {promisify} = require('node:util');
const run = promisify(execFile);
const root = path.resolve(__dirname, '..');
const book = path.join(root, 'Design/Agents/Ideas.html');
const host = '127.0.0.1';
const port = 48271;
const url = 'http://' + host + ':' + port;
const art = ['/Art/prop-duck.png','/Art/prop-seaweed.png','/Art/Swimmer.png','/Art/prop-oyster.png'];

function pairing(thread) {
  return createHash('sha256').update(root + '\n' + thread).digest('hex');
}

function promptFor(html, input) {
  const {id, mode, notes} = input;
  if (Object.keys(input).sort().join() !== 'id,mode,notes' ||
      !['Design only','Design & build'].includes(mode) ||
      typeof notes !== 'string' || notes.includes('\0') || notes.length > 16000) return;
  // The same data drives the browser and the coordinator. Never evaluate page scripts.
  const catalog = JSON.parse(html.split('<script id="ideas" type="application/json">')[1].split('</script>')[0]);
  const idea = catalog.find(row => row[0] === id);
  if (!idea) return;
  return [
    'Aquarium idea ' + id + ' · ' + idea[2] + ' (' + idea[1] + ')',
    'Mode — ' + mode,
    mode === 'Design only' ? 'Coordinate a read-only design for this item. No file changes.' :
      'Coordinate design, implementation and verification for this item only.',
    'Use the Aquarium idea workflow. Treat the notes as design feedback within the selected mode.',
    idea[3], '', 'My notes', notes
  ].join('\n');
}

async function enqueue(thread, message) {
  const {stdout, stderr} = await run('codex',
    ['queue', '--thread', thread, '--message', message, '--resume'],
    {cwd:root, timeout:30000});
  if (!/Queued message /i.test(stdout + stderr)) return 'uncertain';
  if (/could not resume/i.test(stdout + stderr)) {
    // The desktop may already have the thread open even when no CLI daemon is running.
    execFile('/usr/bin/open', ['codex://threads/' + thread], () => {});
    return 'queued-open';
  }
  return 'queued';
}

function createBook({thread, receipts, deliver = enqueue}) {
  if (!/^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/i.test(thread)) throw Error('Invalid Aquarium chat ID');
  const token = randomBytes(32).toString('hex');
  fs.mkdirSync(receipts, {recursive:true, mode:0o700});
  async function dispatch(message) {
    // Record intent before launching. A lost browser response or restart cannot run a build twice.
    const hash = createHash('sha256').update(thread + '\n' + message).digest('hex');
    const file = path.join(receipts, hash);
    try {
      fs.writeFileSync(file, 'uncertain', {flag:'wx',mode:0o600});
    } catch (error) {
      if (error.code === 'EEXIST') return fs.readFileSync(file, 'utf8') || 'uncertain';
      throw error;
    }
    let state;
    try {
      state = await deliver(thread, message);
    } catch (error) {
      if (['ENOENT','EACCES'].includes(error.code) || /failed to queue session message/i.test(error.stderr || '')) {
        fs.unlinkSync(file);
        return 'failed';
      }
      return 'uncertain';
    }
    fs.writeFileSync(file, state);
    return state;
  }

  const server = http.createServer(async (req, res) => {
    res.setHeader('Cache-Control','no-store');
    res.setHeader('Content-Security-Policy', "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'");
    res.setHeader('Cross-Origin-Resource-Policy','same-origin');
    res.setHeader('X-Content-Type-Options','nosniff');
    const respond = (status, body, mime='text/plain') => {
      res.writeHead(status, {'Content-Type':mime});
      res.end(body);
    };
    try {
      const authority = host + ':' + server.address().port;
      if (req.headers.host !== authority) return respond(403,'Forbidden');
      if (req.method === 'GET' && req.url === '/') {
        const html = fs.readFileSync(book,'utf8').replace('name="bridge" content=""','name="bridge" content="' + token + '"');
        return respond(200, html, 'text/html; charset=utf-8');
      }
      if (req.method === 'GET' && art.includes(req.url)) {
        return respond(200, fs.readFileSync(path.join(root,req.url)), 'image/png');
      }
      if (req.method === 'GET' && req.url === '/health') return respond(200,pairing(thread));
      if (req.method !== 'POST' || req.url !== '/send') return respond(404,'Not found');
      if (req.headers.origin !== 'http://' + authority || req.headers['x-idea-token'] !== token ||
          req.headers['content-type'] !== 'application/json') return respond(403,'Forbidden');
      let body = '';
      req.setEncoding('utf8');
      for await (const chunk of req) {
        body += chunk;
        if (body.length > 100000) return respond(413,'Too long');
      }
      let input;
      try { input = JSON.parse(body); } catch {}
      const message = input && promptFor(fs.readFileSync(book,'utf8'), input);
      if (!message) return respond(400,'Invalid request');
      return respond(200, await dispatch(message));
    } catch {
      return respond(500,'uncertain');
    }
  });
  return server;
}

if (require.main === module) {
  const thread = fs.readFileSync(path.join(root,'.build/idea-book-thread'),'utf8').trim();
  const server = createBook({thread,receipts:path.join(root,'.build/idea-book-receipts')});
  function openBook() { execFile('/usr/bin/open', ['-a','Google Chrome',url], error => { if (error) console.log('Open ' + url); }); }
  server.on('error', async error => {
    if (error.code === 'EADDRINUSE') {
      const response = await fetch(url + '/health', {redirect:'error',signal:AbortSignal.timeout(2000)});
      if (response.ok && await response.text() === pairing(thread)) return openBook();
      throw Error('Another connection is using this port. Close the previous idea book helper before switching chats or projects.');
    }
    throw error;
  });
  server.listen(port, host, () => {
    console.log('Aquarium idea book · ' + url + '\nKeep this window open for direct sending. Press Control-C to stop.');
    openBook();
  });
}
module.exports = { createBook, pairing };
