# Lex OS: notes for Claude

## Web pages and YouTube videos
- If you can't open a website or watch a YouTube video yourself, don't stop there. Use Composio:
  - YouTube: `YOUTUBE_GET_VIDEO_DETAILS_BATCH` (title, description, chapters) and the `youtube_transcript` toolkit for captions.
  - Websites: Composio's page scrapers (e.g. `OPENPERPLEX_GET_WEBSITE_TEXT`), or the built-in web fetcher.
- If a Composio tool needs a new connection or costs credits, say so and ask before running it.
