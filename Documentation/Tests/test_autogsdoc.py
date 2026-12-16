"""Build real API references and check their portable styling and navigation."""

from html.parser import HTMLParser
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from urllib.parse import unquote, urlsplit


ROOT = Path(__file__).resolve().parents[2]
PROJECTS = ('InterfaceBuilder', 'GormCore', 'GormObjCHeaderParser')


class Page(HTMLParser):
    def __init__(self, text):
        super().__init__()
        self.links = []
        self.styles = []
        self.frames = []
        self.feed(text)

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if tag == 'a' and 'href' in attrs:
            self.links.append(attrs['href'])
        if tag == 'link' and attrs.get('rel') == 'stylesheet':
            self.styles.append(attrs['href'])
        if tag in ('frame', 'frameset') or attrs.get('target', '').endswith('Frame'):
            self.frames.append(tag)


@unittest.skipUnless(shutil.which('autogsdoc') and shutil.which('gnustep-config'),
                     'GNUstep and autogsdoc are required')
class APIDocumentationTests(unittest.TestCase):
    def test_clean_and_incremental_builds(self):
        with tempfile.TemporaryDirectory(prefix='gorm-doc-test-') as directory:
            root = Path(directory)
            docs = root / 'Documentation'
            docs.mkdir()
            shutil.copy(ROOT / 'Version', root)
            for name in ('GNUmakefile', 'Makefile.postamble',
                         'gorm.1.in', 'gormtool.1.in'):
                shutil.copy(ROOT / 'Documentation' / name, docs)
            for project in PROJECTS:
                (root / project).symlink_to(ROOT / project, target_is_directory=True)
                shutil.copy(ROOT / 'Documentation' / (project + '.gsdoc'), docs)
            command = ['make', '-C', str(docs),
                       'DOCUMENT_NAME=' + ' '.join(PROJECTS), 'DOCUMENT_TEXT_NAME=']
            for build in ('clean', 'incremental'):
                result = subprocess.run(command, capture_output=True, text=True)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                for project in PROJECTS:
                    output = docs / project
                    with self.subTest(build=build, project=project):
                        self.assertEqual((output / 'index.html').read_bytes(),
                                         (output / (project + '.html')).read_bytes())
                        pages = list(output.glob('*.html'))
                        self.assertGreater(len(pages), 5)
                        for file in pages:
                            text = file.read_text()
                            page = Page(text)
                            self.assertFalse(page.frames, file)
                            self.assertIn('content-bar', text, file)
                            self.assertTrue(page.styles, file)
                            for style in page.styles:
                                css = output / style
                                self.assertTrue(css.is_file(), (file, style))
                                self.assertGreater(css.stat().st_size, 0)
                            for href in page.links:
                                url = urlsplit(href)
                                if (url.scheme or url.netloc or not url.path
                                        or url.path.startswith(('/', '../'))):
                                    continue
                                self.assertTrue((output / unquote(url.path)).is_file(),
                                                (file, href))
                            if file.stem not in ('index', project):
                                self.assertIn(project + '.html', page.links, file)


if __name__ == '__main__':
    unittest.main()
