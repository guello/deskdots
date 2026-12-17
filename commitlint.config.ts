import { defineConfig } from '@guello/commitlint-config'

export default defineConfig({
  scopes: ['agents', 'ci', 'deps', 'release'],
  ignores: [message => message.includes('Signed-off-by: dependabot[bot]')],
})
