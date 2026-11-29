package com.umc.movie.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.umc.movie.dto.CreateMovieRecordRequest;
import com.umc.movie.entity.Favorite;
import com.umc.movie.entity.Member;
import com.umc.movie.repository.FavoriteRepository;
import com.umc.movie.repository.MemberRepository;
import com.umc.movie.repository.RatingRepository;
import com.umc.movie.util.JwtUtil;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
// 테스트 트랜잭션이 서비스의 트랜잭션을 대신하지 않도록 @Transactional을 붙이지 않습니다.
class MovieRecordApiTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private MemberRepository memberRepository;

    @Autowired
    private RatingRepository ratingRepository;

    @Autowired
    private FavoriteRepository favoriteRepository;

    @Autowired
    private JwtUtil jwtUtil;

    private Member member;
    private Favorite existingFavorite;
    private String authorizationHeader;

    @BeforeEach
    void setUp() {
        // 테스트 바깥 트랜잭션이 없으므로 준비 데이터는 각 Repository 호출에서 저장됩니다.
        member = memberRepository.save(Member.builder()
                .email("rollback-test@umc.com")
                .password("로그인 API를 거치지 않는 테스트용 비밀번호")
                .nickname("롤백테스터")
                .build());
        existingFavorite = favoriteRepository.save(Favorite.builder()
                .member(member)
                .movieId(550L)
                .build());
        authorizationHeader = "Bearer " + jwtUtil.createAccessToken(member.getMemberId(), member.getEmail());
    }

    @AfterEach
    void tearDown() {
        if (member == null) {
            return;
        }

        // 실패 재현으로 평점이 남더라도 이 테스트가 만든 데이터만 FK 순서에 맞춰 정리합니다.
        Long memberId = member.getMemberId();
        favoriteRepository.deleteAll(favoriteRepository.findByMember_MemberIdOrderByFavoriteIdDesc(memberId));
        ratingRepository.deleteAll(ratingRepository.findByMember_MemberIdOrderByRatingIdDesc(memberId));
        memberRepository.deleteById(memberId);
    }

    @Test
    @DisplayName("이미 즐겨찾기한 영화의 기록 저장에 실패하면 앞서 저장한 평점도 롤백된다")
    void createMovieRecordWhenFavoriteDuplicatedRollsBackRating() throws Exception {
        // given: 즐겨찾기는 있지만 평점은 없는 영화
        Long memberId = member.getMemberId();
        long ratingCountBefore = ratingRepository.count();
        assertThat(ratingRepository.existsByMember_MemberIdAndMovieId(memberId, 550L)).isFalse();
        CreateMovieRecordRequest request = new CreateMovieRecordRequest(550L, 5, "롤백을 확인할 영화 기록", true);

        // when: 평점을 저장한 뒤 즐겨찾기 중복으로 실패한다.
        mockMvc.perform(post("/movie-records")
                        .header(HttpHeaders.AUTHORIZATION, authorizationHeader)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(request)))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.isSuccess").value(false))
                .andExpect(jsonPath("$.code").value("FAVORITE409_1"))
                .andExpect(jsonPath("$.result").isEmpty());

        // then: 서비스 트랜잭션이 끝난 뒤 DB를 다시 조회해 롤백과 기존 데이터 보존을 확인한다.
        assertThat(ratingRepository.count())
                .as("즐겨찾기 등록에 실패하면 먼저 저장한 평점도 롤백되어야 한다")
                .isEqualTo(ratingCountBefore);
        assertThat(ratingRepository.existsByMember_MemberIdAndMovieId(memberId, 550L)).isFalse();
        assertThat(favoriteRepository.findByMember_MemberIdAndMovieId(memberId, 550L))
                .hasValueSatisfying(favorite ->
                        assertThat(favorite.getFavoriteId()).isEqualTo(existingFavorite.getFavoriteId()));
    }
}
