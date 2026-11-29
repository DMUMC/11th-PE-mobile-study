package com.umc.movie.config;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.Operation;
import io.swagger.v3.oas.models.info.Info;
import io.swagger.v3.oas.models.media.Content;
import io.swagger.v3.oas.models.media.MediaType;
import io.swagger.v3.oas.models.responses.ApiResponse;
import io.swagger.v3.oas.models.responses.ApiResponses;
import io.swagger.v3.oas.models.security.SecurityRequirement;
import io.swagger.v3.oas.models.security.SecurityScheme;
import java.util.List;
import org.springdoc.core.customizers.OpenApiCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class OpenApiConfig {

    public static final String BEARER_AUTH = "bearerAuth";

    @Bean
    OpenAPI movieOpenApi() {
        return new OpenAPI()
                .info(new Info().title("영화 평점 서비스 API").version("v1")
                        .description("UMC 11기 백엔드 워크북에서 만든 회원/평점/즐겨찾기 API 문서입니다."))
                .schemaRequirement(BEARER_AUTH, new SecurityScheme()
                        .type(SecurityScheme.Type.HTTP).scheme("bearer").bearerFormat("JWT"));
    }

    @Bean
    OpenApiCustomizer apiDocumentation(ObjectMapper mapper) {
        return openApi -> {
            var paths = openApi.getPaths();
            document(paths.get("/ratings").getPost(), "평점 등록", "201", """
                    {
                      "isSuccess": true, "code": "COMMON201", "message": "평점을 등록했습니다.",
                      "result": {
                        "ratingId": 1, "movieId": 550, "score": 5, "comment": "다시 보고 싶은 영화입니다.",
                        "createdAt": "2026-09-13T21:00:00", "updatedAt": "2026-09-13T21:00:00"
                      }
                    }
                    """, mapper,
                    "400|COMMON4001|별점은 1점 이상이어야 합니다.",
                    "404|MEMBER404_1|해당 회원을 찾을 수 없습니다.",
                    "409|RATING409_1|이미 이 영화에 평점을 남기셨습니다.");
            document(paths.get("/ratings/{ratingId}").getPatch(), "평점 수정", "200", """
                    {
                      "isSuccess": true, "code": "COMMON200", "message": "평점을 수정했습니다.",
                      "result": {
                        "ratingId": 1, "movieId": 550, "score": 4, "comment": "두 번째 감상도 좋았습니다.",
                        "createdAt": "2026-09-13T21:00:00", "updatedAt": "2026-09-13T22:00:00"
                      }
                    }
                    """, mapper,
                    "400|COMMON4001|별점은 1점 이상이어야 합니다.",
                    "403|RATING403_1|본인이 작성한 평점만 수정하거나 삭제할 수 있습니다.",
                    "404|RATING404_1|해당 평점을 찾을 수 없습니다.");
            document(paths.get("/ratings/{ratingId}").getDelete(), "평점 삭제", "200", """
                    { "isSuccess": true, "code": "COMMON200", "message": "평점을 삭제했습니다.", "result": null }
                    """, mapper,
                    "403|RATING403_1|본인이 작성한 평점만 수정하거나 삭제할 수 있습니다.",
                    "404|RATING404_1|해당 평점을 찾을 수 없습니다.");
            documentPublic(paths.get("/members/{memberId}/ratings").getGet(), "회원별 평점 조회", "200", """
                    [
                      {
                        "ratingId": 1, "movieId": 550, "score": 5, "comment": "다시 보고 싶은 영화입니다.",
                        "createdAt": "2026-09-13T21:00:00", "updatedAt": "2026-09-13T21:00:00"
                      }
                    ]
                    """, mapper, "404|MEMBER404_1|해당 회원을 찾을 수 없습니다.");
            document(paths.get("/members/me").getGet(), "내 정보 조회", "200", """
                    {
                      "isSuccess": true, "code": "COMMON200", "message": "회원 정보를 조회했습니다.",
                      "result": { "email": "challenger@umc.com", "nickname": "영화조아", "createdAt": "2026-09-13T21:00:00" }
                    }
                    """, mapper, "404|MEMBER404_1|해당 회원을 찾을 수 없습니다.");
            document(paths.get("/members/me").getPatch(), "내 정보 수정", "200", """
                    {
                      "isSuccess": true, "code": "COMMON200", "message": "회원 정보를 수정했습니다.",
                      "result": { "email": "challenger@umc.com", "nickname": "영화조아2", "createdAt": "2026-09-13T21:00:00" }
                    }
                    """, mapper,
                    "400|COMMON4001|닉네임은 2자 이상 12자 이하여야 합니다.",
                    "404|MEMBER404_1|해당 회원을 찾을 수 없습니다.",
                    "409|MEMBER409_1|이미 사용 중인 닉네임입니다.");
            document(paths.get("/favorites").getGet(), "내 즐겨찾기 목록 조회", "200",
                    "{\"isSuccess\":true,\"code\":\"COMMON200\",\"message\":\"내 즐겨찾기 목록을 조회했습니다.\",\"result\":[{\"favoriteId\":1,\"movieId\":550,\"createdAt\":\"2026-09-06T21:00:00\"}]}", mapper);
            document(paths.get("/favorites/{movieId}").getGet(), "즐겨찾기 여부 조회", "200",
                    "{\"isSuccess\":true,\"code\":\"COMMON200\",\"message\":\"즐겨찾기 여부를 조회했습니다.\",\"result\":{\"isFavorite\":true}}", mapper);
            document(paths.get("/favorites/{movieId}").getDelete(), "즐겨찾기 해제", "200",
                    "{\"isSuccess\":true,\"code\":\"COMMON200\",\"message\":\"즐겨찾기를 해제했습니다.\",\"result\":null}", mapper,
                    "404|FAVORITE404_1|즐겨찾기한 영화를 찾을 수 없습니다.");
            document(paths.get("/movie-records").getPost(), "평점과 즐겨찾기 함께 저장", "201",
                    "{\"isSuccess\":true,\"code\":\"COMMON201\",\"message\":\"영화 기록을 저장했습니다.\",\"result\":{\"rating\":{\"ratingId\":1,\"movieId\":238,\"score\":5,\"comment\":\"다시 보고 싶은 영화입니다.\",\"createdAt\":\"2026-09-06T21:10:00\",\"updatedAt\":\"2026-09-06T21:10:00\"},\"favorite\":{\"favoriteId\":2,\"movieId\":238,\"createdAt\":\"2026-09-06T21:10:00\"}}}", mapper,
                    "400|COMMON4001|영화 ID는 양수여야 합니다.", "404|MEMBER404_1|해당 회원을 찾을 수 없습니다.", "409|RATING409_1|이미 이 영화에 평점을 남기셨습니다.", "409|FAVORITE409_1|이미 이 영화를 즐겨찾기하셨습니다.");
        };
    }

    private void document(Operation operation, String summary, String successStatus, String success,
                          ObjectMapper mapper, String... errors) {
        documentPublic(operation, summary, successStatus, success, mapper, errors);
        operation.security(List.of(new SecurityRequirement().addList(BEARER_AUTH)));
        addError(operation.getResponses(), mapper, "401|AUTH401_2|로그인이 필요한 요청입니다.");
        addError(operation.getResponses(), mapper, "401|AUTH401_3|유효하지 않은 토큰입니다.");
        addError(operation.getResponses(), mapper, "401|AUTH401_4|토큰이 만료되었습니다. 다시 로그인해주세요.");
    }

    private void documentPublic(Operation operation, String summary, String successStatus, String success,
                                ObjectMapper mapper, String... errors) {
        operation.summary(summary);
        ApiResponses responses = new ApiResponses();
        responses.addApiResponse(successStatus, response("성공", success, mapper));
        for (String error : errors) {
            addError(responses, mapper, error);
        }
        operation.setResponses(responses);
    }

    private void addError(ApiResponses responses, ObjectMapper mapper, String error) {
        String[] fields = error.split("\\|", 3);
        String json = "{\"isSuccess\":false,\"code\":\"" + fields[1]
                + "\",\"message\":\"" + fields[2] + "\",\"result\":null}";
        ApiResponse response = responses.computeIfAbsent(fields[0], key ->
                new ApiResponse().description("실패 코드 예시").content(new Content()
                        .addMediaType("application/json", new MediaType())));
        try {
            response.getContent().get("application/json").addExamples(fields[1],
                    new io.swagger.v3.oas.models.examples.Example().value(mapper.readValue(json, Object.class)));
        } catch (JsonProcessingException e) {
            throw new IllegalStateException("API 응답 예시를 생성하지 못했습니다.", e);
        }
    }

    private ApiResponse response(String description, String json, ObjectMapper mapper) {
        try {
            return new ApiResponse().description(description).content(new Content()
                    .addMediaType("application/json", new MediaType().example(mapper.readValue(json, Object.class))));
        } catch (JsonProcessingException e) {
            throw new IllegalStateException("API 응답 예시를 생성하지 못했습니다.", e);
        }
    }
}
