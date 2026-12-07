const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');

const webRoot = path.resolve(process.argv[2] || path.join(__dirname, '../../web'));
const firstPort = Number(process.argv[3] || 8301);
const appCount = Number(process.argv[4] || 3);
if (![2, 3].includes(appCount)) {
  console.error('Choose two or three demo apps.');
  process.exit(1);
}
const sourceCheckout = fs.existsSync(path.join(webRoot, 'apps/student_app/pubspec.yaml'));
const appFolders = { student: 'student_app', counsellor: 'counsellor_app', admin: 'admin_dashboard' };
const contentTypes = {
  '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json',
  '.wasm': 'application/wasm', '.png': 'image/png', '.svg': 'image/svg+xml',
  '.jpg': 'image/jpeg', '.css': 'text/css', '.ttf': 'font/ttf',
  '.otf': 'font/otf', '.woff2': 'font/woff2', '.ico': 'image/x-icon',
};

const appNames = ['student', 'counsellor', 'admin'].slice(0, appCount);
for (const [index, appName] of appNames.entries()) {
  let appRoot = path.join(webRoot, appName);
  if (sourceCheckout) {
    appRoot = path.join(webRoot, 'apps', appFolders[appName], 'build/web');
  }
  if (!fs.existsSync(path.join(appRoot, 'index.html'))) {
    console.error('The required web builds are missing. Build the selected demo apps first.');
    process.exit(1);
  }
  const server = http.createServer((request, response) => {
    if (!['GET', 'HEAD'].includes(request.method)) {
      response.writeHead(405); response.end(); return;
    }
    let pathname;
    try {
      pathname = decodeURIComponent(new URL(request.url, 'http://127.0.0.1').pathname);
    } catch (_) {
      response.writeHead(400); response.end(); return;
    }
    if (pathname === '/') pathname = '/index.html';
    const filePath = path.resolve(appRoot, `.${pathname}`);
    if (!filePath.startsWith(`${appRoot}${path.sep}`)) {
      response.writeHead(403); response.end(); return;
    }
    fs.stat(filePath, (error, information) => {
      if (error || !information.isFile()) {
        response.writeHead(404); response.end(); return;
      }
      response.writeHead(200, {
        'Content-Type': contentTypes[path.extname(filePath)] || 'application/octet-stream',
        'Cache-Control': 'no-store',
      });
      if (request.method === 'HEAD') { response.end(); return; }
      const stream = fs.createReadStream(filePath);
      stream.on('error', () => response.destroy());
      stream.pipe(response);
    });
  });
  server.on('error', () => {
    console.error(`Cannot start ${appName}. Check that port ${firstPort + index} is free.`);
    process.exit(1);
  });
  server.listen(firstPort + index, '127.0.0.1', () => {
    console.log(`${appName}: http://127.0.0.1:${firstPort + index}`);
  });
}
