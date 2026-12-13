import {
  Column,
  CreateDateColumn,
  Entity,
  JoinColumn,
  ManyToOne,
  PrimaryGeneratedColumn,
  Unique,
} from 'typeorm';
import { Member } from './member.entity';
@Entity('favorites')
@Unique('uq_favorites_member_movie', ['memberId', 'movieId'])
export class Favorite {
  @PrimaryGeneratedColumn() id: number;
  @Column({ name: 'member_id', type: 'int' }) memberId: number;
  @ManyToOne(() => Member, { nullable: false, onDelete: 'CASCADE' })
  @JoinColumn({ name: 'member_id' })
  member: Member;
  @Column({ name: 'movie_id', type: 'int' }) movieId: number;
  @CreateDateColumn({ name: 'created_at', type: 'datetime' }) createdAt: Date;
}
