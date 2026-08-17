package jp.example.library.service;

import jp.example.library.dto.BookDetailResponse;
import jp.example.library.dto.BookDetailResponse.CollectionInfo;
import jp.example.library.dto.BookResponse;
import jp.example.library.dto.BookSearchResponse;
import jp.example.library.dto.BookSearchResponse.BookSummary;
import jp.example.library.dto.BookSearchResponse.LibrarySummary;
import jp.example.library.dto.CreateBookRequest;
import jp.example.library.exception.DuplicateIsbnException;
import jp.example.library.model.Book;
import jp.example.library.model.Collection;
import jp.example.library.repository.BookRepository;
import jp.example.library.repository.CollectionRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Optional;

@Service
@Transactional(readOnly = true)
public class BookService {

    private final BookRepository bookRepository;
    private final CollectionRepository collectionRepository;

    public BookService(BookRepository bookRepository, CollectionRepository collectionRepository) {
        this.bookRepository = bookRepository;
        this.collectionRepository = collectionRepository;
    }

    /**
     * キーワードでタイトル/著者を部分一致検索し、各書籍の所蔵情報を付加して返す
     */
    public BookSearchResponse searchBooks(String keyword) {
        var books = bookRepository.searchByKeyword(keyword);
        List<BookSummary> summaries = books.stream().map(book -> {
            List<Collection> collections = collectionRepository.findByBookIdWithLibrary(book.getBookId());
            List<LibrarySummary> libs = collections.stream()
                    .map(c -> new LibrarySummary(
                            c.getLibrary().getLibraryId(),
                            c.getLibrary().getName(),
                            c.getIsAvailable()))
                    .toList();
            return new BookSummary(
                    book.getBookId(),
                    book.getTitle(),
                    book.getAuthor(),
                    book.getPublisher(),
                    book.getPublishedYear(),
                    libs);
        }).toList();
        return new BookSearchResponse(summaries.size(), summaries);
    }

    /**
     * 書籍 ID で詳細情報を取得する（所蔵館・住所・貸出状況を含む）
     */
    public Optional<BookDetailResponse> getBookDetail(Integer bookId) {
        return bookRepository.findById(bookId).map(book -> {
            List<Collection> collections = collectionRepository.findByBookIdWithLibrary(bookId);
            List<CollectionInfo> collectionInfos = collections.stream()
                    .map(c -> new CollectionInfo(
                            c.getCollectionId(),
                            c.getLibrary().getLibraryId(),
                            c.getLibrary().getName(),
                            c.getLibrary().getAddress(),
                            c.getIsAvailable()))
                    .toList();
            return new BookDetailResponse(
                    book.getBookId(),
                    book.getIsbn(),
                    book.getTitle(),
                    book.getAuthor(),
                    book.getPublisher(),
                    book.getPublishedYear(),
                    collectionInfos);
        });
    }

    /**
     * 蔵書（書籍）を追加する（管理者用）。ISBN が重複する場合は例外を投げる。
     */
    @Transactional
    public BookResponse addBook(CreateBookRequest request) {
        if (bookRepository.existsByIsbn(request.getIsbn())) {
            throw new DuplicateIsbnException("指定された ISBN の書籍は既に登録されています。");
        }
        Book book = new Book();
        book.setIsbn(request.getIsbn());
        book.setTitle(request.getTitle());
        book.setAuthor(request.getAuthor());
        book.setPublisher(request.getPublisher());
        book.setPublishedYear(request.getPublishedYear());
        Book saved = bookRepository.save(book);
        return new BookResponse(
                saved.getBookId(),
                saved.getIsbn(),
                saved.getTitle(),
                saved.getAuthor(),
                saved.getPublisher(),
                saved.getPublishedYear());
    }
}
