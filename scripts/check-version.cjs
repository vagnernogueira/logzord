const assert = require('node:assert/strict')
const version = require('node:fs').readFileSync('versions/logzord.txt', 'utf8').trim()
const number = '(0|[1-9][0-9]*)'
assert.match(version, new RegExp('^' + [number, number, number].join('\\.') + '(-rc\\.[1-9][0-9]*)?$'))
for (const dir of ['', 'backend', 'frontend']) {
  assert.equal(require('../' + (dir ? dir + '/' : '') + 'package.json').version, version)
  assert.equal(require('../package-lock.json').packages[dir].version, version)
}
assert.deepEqual(require('../delivery.json').components, [
  { id: 'logzord', profile: 'web', tagPrefix: 'v', outputs: ['logzord'], imageLayout: 'root' }
])
