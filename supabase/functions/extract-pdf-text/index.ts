import "jsr:@supabase/functions-js/edge-runtime.d.ts"

// Load pdfjs-dist from npm
const pdfjsLib = await import('npm:pdfjs-dist@4.0.379')

Deno.serve(async (req: Request) => {
  try {
    const { pdfUrl, type } = await req.json()
    if (!pdfUrl) {
      return new Response(
        JSON.stringify({ error: 'pdfUrl is required' }),
        { status: 400, headers: { 'Content-Type': 'application/json' } }
      )
    }

    const pdfResponse = await fetch(pdfUrl)
    if (!pdfResponse.ok) {
      return new Response(
        JSON.stringify({ error: `Failed to fetch PDF: ${pdfResponse.status}` }),
        { status: 500, headers: { 'Content-Type': 'application/json' } }
      )
    }

    const pdfBytes = await pdfResponse.arrayBuffer()
    const data = new Uint8Array(pdfBytes)

    // Load PDF with pdfjs-dist
    const doc = await pdfjsLib.getDocument({ data }).promise
    let fullText = ''

    for (let i = 1; i <= doc.numPages; i++) {
      const page = await doc.getPage(i)
      const textContent = await page.getTextContent()

      // Group text items by Y position (lines)
      const linesMap = new Map<number, { x: number; text: string }[]>()
      for (const item of textContent.items) {
        if ('str' in item && item.str.trim()) {
          const y = Math.round(item.transform[5] * 10) // Round Y to group nearby items
          const x = item.transform[4]
          if (!linesMap.has(y)) linesMap.set(y, [])
          linesMap.get(y)!.push({ x, text: item.str })
        }
      }

      // Sort lines by Y (top to bottom)
      const sortedYs = Array.from(linesMap.keys()).sort((a, b) => b - a)

      for (const y of sortedYs) {
        const items = linesMap.get(y)!
        // Sort items by X (left to right) within each line
        items.sort((a, b) => a.x - b.x)
        const line = items.map(i => i.text).join('')
        fullText += line + '\n'
      }
      fullText += '\n---PAGE BREAK---\n'
    }

    return new Response(
      JSON.stringify({ text: fullText, numPages: doc.numPages, type: type || 'unknown' }),
      { headers: { 'Content-Type': 'application/json' } }
    )
  } catch (error) {
    return new Response(
      JSON.stringify({ error: String(error), text: '' }),
      { status: 500, headers: { 'Content-Type': 'application/json' } }
    )
  }
})
