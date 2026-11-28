/// A word to learn: a picture, and the word in both languages.
class LearnWord {
  const LearnWord(this.emoji, this.en, this.ar, this.category);
  final String emoji;
  final String en;
  final String ar;
  final String category;
}

/// Categories, in the order a child meets them.
const List<String> learnCategories = [
  'animals',
  'fruits',
  'colors',
  'home',
  'numbers'
];

const List<LearnWord> learnWords = [
  // Animals
  LearnWord('🐶', 'dog', 'كلب', 'animals'),
  LearnWord('🐱', 'cat', 'قطة', 'animals'),
  LearnWord('🐰', 'rabbit', 'أرنب', 'animals'),
  LearnWord('🐦', 'bird', 'عصفور', 'animals'),
  LearnWord('🐟', 'fish', 'سمكة', 'animals'),
  LearnWord('🐴', 'horse', 'حصان', 'animals'),
  LearnWord('🐮', 'cow', 'بقرة', 'animals'),
  LearnWord('🐑', 'sheep', 'خروف', 'animals'),
  LearnWord('🐫', 'camel', 'جمل', 'animals'),
  LearnWord('🦁', 'lion', 'أسد', 'animals'),
  LearnWord('🐘', 'elephant', 'فيل', 'animals'),
  LearnWord('🐢', 'turtle', 'سلحفاة', 'animals'),
  // Fruits
  LearnWord('🍎', 'apple', 'تفاحة', 'fruits'),
  LearnWord('🍌', 'banana', 'موزة', 'fruits'),
  LearnWord('🍊', 'orange', 'برتقالة', 'fruits'),
  LearnWord('🍇', 'grapes', 'عنب', 'fruits'),
  LearnWord('🍉', 'watermelon', 'بطيخ', 'fruits'),
  LearnWord('🍓', 'strawberry', 'فراولة', 'fruits'),
  LearnWord('🍋', 'lemon', 'ليمون', 'fruits'),
  LearnWord('🍑', 'peach', 'خوخ', 'fruits'),
  // Colors
  LearnWord('🔴', 'red', 'أحمر', 'colors'),
  LearnWord('🔵', 'blue', 'أزرق', 'colors'),
  LearnWord('🟢', 'green', 'أخضر', 'colors'),
  LearnWord('🟡', 'yellow', 'أصفر', 'colors'),
  LearnWord('⚫', 'black', 'أسود', 'colors'),
  LearnWord('⚪', 'white', 'أبيض', 'colors'),
  LearnWord('🟣', 'purple', 'بنفسجي', 'colors'),
  LearnWord('🟠', 'orange', 'برتقالي', 'colors'),
  // Home
  LearnWord('🏠', 'house', 'بيت', 'home'),
  LearnWord('🚪', 'door', 'باب', 'home'),
  LearnWord('🪟', 'window', 'نافذة', 'home'),
  LearnWord('🛏️', 'bed', 'سرير', 'home'),
  LearnWord('🪑', 'chair', 'كرسي', 'home'),
  LearnWord('📚', 'book', 'كتاب', 'home'),
  LearnWord('⚽', 'ball', 'كرة', 'home'),
  LearnWord('🥛', 'milk', 'حليب', 'home'),
  LearnWord('💧', 'water', 'ماء', 'home'),
  LearnWord('🍞', 'bread', 'خبز', 'home'),
  // Numbers
  LearnWord('1️⃣', 'one', 'واحد', 'numbers'),
  LearnWord('2️⃣', 'two', 'اثنان', 'numbers'),
  LearnWord('3️⃣', 'three', 'ثلاثة', 'numbers'),
  LearnWord('4️⃣', 'four', 'أربعة', 'numbers'),
  LearnWord('5️⃣', 'five', 'خمسة', 'numbers'),
  LearnWord('6️⃣', 'six', 'ستة', 'numbers'),
  LearnWord('7️⃣', 'seven', 'سبعة', 'numbers'),
  LearnWord('8️⃣', 'eight', 'ثمانية', 'numbers'),
  LearnWord('9️⃣', 'nine', 'تسعة', 'numbers'),
  LearnWord('🔟', 'ten', 'عشرة', 'numbers'),
];
