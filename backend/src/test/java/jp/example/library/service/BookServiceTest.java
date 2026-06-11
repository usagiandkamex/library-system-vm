package jp.example.library.service;

import jp.example.library.model.Book;
import jp.example.library.model.Collection;
import jp.example.library.model.Library;
import jp.example.library.repository.BookRepository;
import jp.example.library.repository.CollectionRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class BookServiceTest {

    @Mock
    private BookRepository bookRepository;

    @Mock
    private CollectionRepository collectionRepository;

    @InjectMocks
    private BookService bookService;

    private Book sampleBook;
    private Library sampleLibrary;
    private Collection sampleCollection;

    @BeforeEach
    void setUp() {
        sampleLibrary = new Library();
        sampleLibrary.setLibraryId(1);
        sampleLibrary.setName("中央図書館");
        sampleLibrary.setAddress("東京都千代田区1-1");

        sampleBook = new Book();
        sampleBook.setBookId(1);
        sampleBook.setIsbn("978-4-00-000001-0");
        sampleBook.setTitle("吾輩は猫である");
        sampleBook.setAuthor("夏目漱石");
        sampleBook.setPublisher("岩波書店");
        sampleBook.setPublishedYear((short) 1905);

        sampleCollection = new Collection();
        sampleCollection.setCollectionId(1);
        sampleCollection.setBook(sampleBook);
        sampleCollection.setLibrary(sampleLibrary);
        sampleCollection.setIsAvailable(true);
    }

    @Test
    void searchBooks_タイトルで検索して結果を返す() {
        when(bookRepository.searchByKeyword("猫")).thenReturn(List.of(sampleBook));
        when(collectionRepository.findByBookIdWithLibrary(1)).thenReturn(List.of(sampleCollection));

        var result = bookService.searchBooks("猫");

        assertThat(result.getTotalCount()).isEqualTo(1);
        assertThat(result.getBooks()).hasSize(1);
        assertThat(result.getBooks().get(0).getTitle()).isEqualTo("吾輩は猫である");
        assertThat(result.getBooks().get(0).getLibraries()).hasSize(1);
    }

    @Test
    void searchBooks_著者名で検索して結果を返す() {
        when(bookRepository.searchByKeyword("漱石")).thenReturn(List.of(sampleBook));
        when(collectionRepository.findByBookIdWithLibrary(1)).thenReturn(List.of(sampleCollection));

        var result = bookService.searchBooks("漱石");

        assertThat(result.getTotalCount()).isEqualTo(1);
        assertThat(result.getBooks().get(0).getAuthor()).isEqualTo("夏目漱石");
    }

    @Test
    void searchBooks_0件の場合は空リストを返す() {
        when(bookRepository.searchByKeyword("存在しないキーワード")).thenReturn(List.of());

        var result = bookService.searchBooks("存在しないキーワード");

        assertThat(result.getTotalCount()).isZero();
        assertThat(result.getBooks()).isEmpty();
    }

    @Test
    void getBookDetail_正常系_書籍詳細を返す() {
        when(bookRepository.findById(1)).thenReturn(Optional.of(sampleBook));
        when(collectionRepository.findByBookIdWithLibrary(1)).thenReturn(List.of(sampleCollection));

        var result = bookService.getBookDetail(1);

        assertThat(result).isPresent();
        assertThat(result.get().getBookId()).isEqualTo(1);
        assertThat(result.get().getIsbn()).isEqualTo("978-4-00-000001-0");
        assertThat(result.get().getCollections()).hasSize(1);
        assertThat(result.get().getCollections().get(0).getLibraryName()).isEqualTo("中央図書館");
        assertThat(result.get().getCollections().get(0).isAvailable()).isTrue();
    }

    @Test
    void getBookDetail_書籍が存在しない場合はEmptyを返す() {
        when(bookRepository.findById(999)).thenReturn(Optional.empty());

        var result = bookService.getBookDetail(999);

        assertThat(result).isEmpty();
    }
}
