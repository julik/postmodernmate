// Runs at the end of the Markdown Preview page, see Commands/Markdown preview.plist
// In a block, as a refresh runs it again in the same window.
{
	for (const code of document.querySelectorAll('pre > code[class*="language-"]')) {
		const language = code.className.replace(/^.*?language-(\S+).*$/, '$1');
		if (language.toLowerCase() === 'mermaid' && window.pele) {
			const diagram = document.createElement('div');
			diagram.className = 'mermaid';
			diagram.id = code.parentNode.id; // may be the element to scroll to
			code.parentNode.replaceWith(diagram);
			pele.mount(diagram, code.textContent);
		} else if (window.hljs?.getLanguage(language)) {
			hljs.highlightElement(code);
		}
	}

	// Links within the page: <base> would make them lead to the document’s file.
	// Headings are named as on GitHub.
	const headings = new Map();
	for (const heading of document.querySelectorAll('h1, h2, h3, h4, h5, h6')) {
		const slug = heading.textContent.trim().toLowerCase().replace(/[^\p{L}\p{M}\p{N}\p{Pc}\- ]/gu, '').replace(/ /g, '-');
		let name = slug;
		for (let i = 1; headings.has(name); ++i)
			name = `${slug}-${i}`;
		headings.set(name, heading);
	}

	document.addEventListener('click', (event) => {
		const href = event.target.closest?.('a[href^="#"]')?.getAttribute('href');
		if (!href)
			return;
		event.preventDefault();
		let name = href.slice(1);
		try { name = decodeURIComponent(name); } catch { }
		(document.getElementById(name) ?? headings.get(name.toLowerCase()))?.scrollIntoView();
	});
}
