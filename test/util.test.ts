import { test } from 'node:test';
import assert from 'node:assert/strict';
import { repoFromUrl, reposInText, num } from '../src/util.ts';

test('repoFromUrl lấy owner/repo, chữ thường, bỏ .git và đường dẫn phụ', () => {
  assert.equal(repoFromUrl('https://github.com/Figma-Tools/Figma-Auto-Layout-Pro/tree/main/x'), 'figma-tools/figma-auto-layout-pro');
  assert.equal(repoFromUrl('https://github.com/a/b.git'), 'a/b');
  assert.equal(repoFromUrl('https://github.com/topics/claude-skills'), undefined);
  assert.equal(repoFromUrl('https://example.com/a/b'), undefined);
});

test('reposInText gom kho không trùng', () => {
  assert.deepEqual(reposInText('see https://github.com/A/b and https://github.com/a/B/issues/1 and https://github.com/c/d)'), ['a/b', 'c/d']);
});

test('num đọc số có dấu phẩy', () => {
  assert.equal(num('1,050'), 1050);
  assert.equal(num('x'), undefined);
});
