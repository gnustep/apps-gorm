"""Check release-note versioning and the NEWS/ANNOUNCE Texinfo boundary."""

from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]


class ReleaseNotesTests(unittest.TestCase):
    def test_latest_section_matches_version(self):
        version_file = (ROOT / 'Version').read_text()
        version = '.'.join(re.search(r'^' + key + r'=(\d+)$', version_file,
                                    re.MULTILINE).group(1)
                           for key in ('MAJOR_VERSION', 'MINOR_VERSION',
                                       'SUBMINOR_VERSION'))
        news = (ROOT / 'Documentation/news.texi').read_text()
        sections = re.findall(r'@section Noteworthy changes in version @samp\{([^}]+)\}',
                              news)
        self.assertEqual(sections[0], version)
        self.assertEqual(len(sections), len(set(sections)))
        current, history = news.split('@ifclear ANNOUNCE-ONLY', 1)
        self.assertEqual(current.count('@section Noteworthy changes'), 1)
        self.assertIn('@samp{1.5.0}', history)

    @unittest.skipUnless(shutil.which('makeinfo'), 'makeinfo is required for rendering')
    def test_release_documents_render_with_download_url(self):
        with tempfile.TemporaryDirectory() as directory:
            temp = Path(directory)
            version_file = (ROOT / 'Version').read_text()
            values = dict(re.findall(r'^(\w+)=(\d+(?:\.\d+)*)$', version_file,
                                     re.MULTILINE))
            version = '.'.join(values[key] for key in (
                'MAJOR_VERSION', 'MINOR_VERSION', 'SUBMINOR_VERSION'))
            (temp / 'version.texi').write_text('@set GORM-VERSION ' + version + '\n')
            for name in ('news.texi', 'announce.texi', 'readme.texi', 'install.texi'):
                shutil.copy(ROOT / 'Documentation' / name, temp / name)
            for source in ('news.texi', 'announce.texi', 'readme.texi', 'install.texi'):
                with self.subTest(source=source):
                    result = subprocess.run(
                        ['makeinfo', '--plaintext', '--no-headers',
                         '-D', 'TEXT-ONLY', '-o', '-', source],
                        cwd=temp, capture_output=True, text=True)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertIn('https://github.com/gnustep/apps-gorm/releases',
                                  result.stdout)
                    if source in ('news.texi', 'announce.texi'):
                        self.assertIn('Noteworthy changes in version', result.stdout)
                        self.assertIn(version, result.stdout)
                        self.assertIn('Scripts/release.sh', result.stdout)
                    if source == 'announce.texi':
                        self.assertNotIn('1.5.0', result.stdout)
                    elif source == 'news.texi':
                        self.assertIn('1.5.0', result.stdout)


if __name__ == '__main__':
    unittest.main()
