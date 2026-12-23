import { test, expect, type Page } from '@playwright/test'
import { expectVisibleFocus } from './helpers'

// Checks of the checks themselves, on small pages made here: the app embeds
// no frame, and its CSP would refuse one from another site

const EMBED_URL = 'https://player.example.net/'
const OUTLINE = '<style>:focus { outline: 3px solid }</style>'
const NO_OUTLINE = '<style>:focus { outline: none }</style>'
const TWO_BUTTONS = '<button>Play</button><button>Mute</button>'

/** A page with a link, a frame from another site holding `embedded`, and a link */
async function openPageWithFrame(page: Page, embedded: string) {
  await page.route('https://app.example.com/', route => route.fulfill({
    contentType: 'text/html',
    body: `${OUTLINE}<a href="#a">Before</a><iframe title="Player" src="${EMBED_URL}"></iframe><a href="#b">After</a>`,
  }))
  await page.route(EMBED_URL, route => route.fulfill({ contentType: 'text/html', body: embedded }))
  await page.goto('https://app.example.com/')
}

test.describe('expectVisibleFocus', () => {
  test('counts a frame as one stop, outlined by the element focused inside it', async ({ page }) => {
    await openPageWithFrame(page, OUTLINE + TWO_BUTTONS)

    await expectVisibleFocus(page, 3)
  })

  test('fails on a frame whose focused element has no outline', async ({ page }) => {
    await openPageWithFrame(page, NO_OUTLINE + TWO_BUTTONS)

    await expect(expectVisibleFocus(page, 3)).rejects.toThrow(/stops without a visible focus[^]*iframe .*Player/)
  })

  test('looks through a frame within a frame', async ({ page }) => {
    const nested = (style: string) => `<iframe title="Inner" srcdoc="${style}<button>Play</button>"></iframe>`

    await openPageWithFrame(page, nested(OUTLINE))
    await expectVisibleFocus(page, 3)

    await openPageWithFrame(page, nested(NO_OUTLINE))
    await expect(expectVisibleFocus(page, 3)).rejects.toThrow(/stops without a visible focus[^]*iframe .*Player/)
  })
})
