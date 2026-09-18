const fs = require('fs');
const path = require('path');

const root = path.join('D:', 'pakageing', 'force-app', 'main', 'default', 'lwc');

function walk(dir, files = []) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full, files);
    else if (entry.name.endsWith('.js')) files.push(full);
  }
  return files;
}

function fixCatchBlocks(content) {
  const re = /catch\s*\(\s*err\s*\)\s*\{/g;
  let out = '';
  let last = 0;
  let m;
  while ((m = re.exec(content)) !== null) {
    out += content.slice(last, m.index);
    out += 'catch (err) {';
    let i = m.index + m[0].length;
    let depth = 1;
    const bodyStart = i;
    while (i < content.length && depth > 0) {
      const ch = content[i];
      if (ch === '{') depth += 1;
      else if (ch === '}') depth -= 1;
      i += 1;
    }
    let body = content.slice(bodyStart, i - 1);
    body = body.replace(/variant:\s*'err'/g, "variant: 'error'");
    body = body.replace(/,\s*'err'\s*\)/g, ", 'error')");
    body = body.replace(/(?<![.\w])error(?=\.(body|message|stack))/g, 'err');
    body = body.replace(/noopLogger\(([^,]+),\s*error\s*\)/g, 'noopLogger($1, err)');
    body = body.replace(/JSON\.stringify\(error\)/g, 'JSON.stringify(err)');
    out += body + '}';
    last = i;
  }
  out += content.slice(last);
  return out;
}

let fileCount = 0;
for (const file of walk(root)) {
  const original = fs.readFileSync(file, 'utf8');
  const fixed = fixCatchBlocks(original);
  if (fixed !== original) {
    fs.writeFileSync(file, fixed, 'utf8');
    fileCount += 1;
  }
}
console.log('Fixed files:', fileCount);
